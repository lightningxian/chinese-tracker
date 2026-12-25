"use strict";

// Review 2026-12-09: Cloud Functions for payments, moved out of
// index.js unchanged. Shared setup and helpers come from ../shared.js.
const {
  BOOK_ITEM,
  CLASS_SESSIONS,
  CLASS_TERMS,
  DISCARD_MESSAGES,
  FieldValue,
  HttpsError,
  INVOICES,
  MIDTRANS_SERVER_KEY,
  MIDTRANS_SNAP_URL,
  NOTIFICATIONS,
  PAYMENT_PROOFS,
  TEACHER_RECAPS,
  USERS,
  VOUCHER_HISTORY,
  creditPaidInvoice,
  crypto,
  db,
  expireVouchersNow,
  findPriceItem,
  getStorage,
  latinName,
  linkedTermSnap,
  loadPricing,
  logger,
  nextVoucherCode,
  notifyInvoicePaid,
  onCall,
  onRequest,
  scheduledJob,
  opensVoucher,
  paidAuditDetail,
  payments,
  removeVoucherWithInvoice,
  requireAdmin,
  requireCaller,
  requireStaff,
  sched,
  tday,
  withPriceItem,
  writeAudit,
} = require("../shared");
const vhist = require("../voucher_history");

/**
 * Create a pending invoice and a Midtrans Snap transaction.
 *
 * Staff-only (admin/teacher). Writes the invoice with status "pending" using
 * admin privileges, then calls Midtrans Snap with the Server Key and returns
 * the Snap token + redirect URL. Never flips an invoice to paid — only the
 * webhook does that.
 */
exports.createInvoice = onCall(
  {secrets: [MIDTRANS_SERVER_KEY]},
  async (request) => {
    const auth = request.auth;
    if (!auth) {
      throw new HttpsError("unauthenticated", "Sign in to create invoices.");
    }

    // Build 5: a student buys for themself, a linked parent for the child;
    // staff invoice as before. Pending students are refused here.
    const {profile: caller} = await requireCaller(request);
    const callerRole = (caller && caller.role) || "";

    const data = request.data || {};
    const studentId = String(data.studentId || "").trim() ||
      (callerRole === "student" ? auth.uid : "");
    const dueDate = String(data.dueDate || "").trim();
    const classTermId = String(data.classTermId || "").trim() || null;

    if (!studentId) {
      throw new HttpsError("invalid-argument", "studentId is required.");
    }
    const buyer = payments.buyerRole(caller, auth.uid, studentId);
    if (!buyer) {
      throw new HttpsError("permission-denied",
          "You can only buy for yourself or your own child.", {reason: "not-yours"});
    }
    const selfPurchase = buyer !== "staff";
    if (selfPurchase && data.acceptedTerms !== true) {
      throw new HttpsError("failed-precondition", "Tick the terms first.",
          {reason: "terms"});
    }

    // Amount is authoritative on the server — derive from the Price list and
    // ignore any client-supplied value so a caller can't misprice a sale.
    const pricing = await loadPricing();
    const priceItem = findPriceItem(pricing, {
      priceItemId: data.priceItemId,
      item: data.item,
      packageSize: data.packageSize,
    });
    if (!priceItem) {
      throw new HttpsError(
          "failed-precondition",
          "That item is not on the Price list.",
      );
    }
    // Self-purchases are session packages that are switched on.
    if (selfPurchase && (priceItem.kind !== "sessions" || priceItem.active === false)) {
      throw new HttpsError("failed-precondition", "That package cannot be bought here.",
          {reason: "not-buyable"});
    }
    // Follow-up 2026-11-23: the buyer may pick a class day (an active
    // weekly schedule); the voucher gets it when the payment settles.
    const classDay = String(data.classDay || "").trim();
    let classDayLabel = "";
    if (classDay) {
      const sch = await db.collection("schedules").doc(classDay.replace(/\//g, "_")).get();
      const sd = sch.exists ? sch.data() || {} : null;
      if (!sd || sd.active === false) {
        throw new HttpsError("invalid-argument", "That class day is not on the timetable.",
            {reason: "class-day"});
      }
      classDayLabel = `${sched.WEEKDAY_NAMES[sd.weekday] || ""} ` +
        `${sched.clock(sd.startMinutes)}–${sched.clock(sd.endMinutes)} · ${sd.className || ""}`;
    }

    const amount = priceItem.price;
    const item = priceItem.kind === "book" ? BOOK_ITEM : "package";
    const packageSize = priceItem.sessions;
    const description = priceItem.name;

    const studentSnap = await db.collection(USERS).doc(studentId).get();
    if (!studentSnap.exists) {
      throw new HttpsError("not-found", "Student not found.");
    }
    const student = studentSnap.data() || {};
    // Owner 2026-12-15 (no fixed teacher per student): the invoice keeps who
    // recorded it (a teacher), not the student's teacher.
    const teacherId = callerRole === "teacher" ? auth.uid : "";
    const studentName = student.nameIndonesian || student.name || "Student";

    // One open self-purchase at a time: a second Buy reuses its payment link.
    if (selfPurchase) {
      const open = await db.collection(INVOICES)
          .where("studentId", "==", studentId).where("status", "==", "pending").get();
      const mine = open.docs.find((d) => (d.data() || {}).selfPurchase === true &&
        (d.data() || {}).redirectUrl);
      if (mine) {
        const inv = mine.data() || {};
        return {invoiceId: mine.id, snapToken: inv.snapToken || null,
          redirectUrl: inv.redirectUrl || null, reused: true};
      }
    }


    // A linked voucher must be this student's (otherwise the payment would
    // mark someone else's voucher paid).
    if (classTermId) {
      const termSnap = await db.collection(CLASS_TERMS).doc(classTermId).get();
      if (!termSnap.exists || (termSnap.data() || {}).studentId !== studentId) {
        throw new HttpsError(
            "invalid-argument", "That voucher does not belong to this student.",
        );
      }
    }

    const orderId =
      `ES-INV-${Date.now()}-${crypto.randomBytes(3).toString("hex")}`;
    const invoiceRef = db.collection(INVOICES).doc();

    await invoiceRef.set({
      invoiceNumber: orderId,
      studentId,
      studentName,
      teacherId,
      item,
      description,
      packageSize,
      priceItemId: priceItem.id,
      kind: priceItem.kind,
      sessions: priceItem.sessions,
      // Build 5: the voucher's Chinese name and validity travel with it.
      nameChinese: priceItem.nameChinese || "",
      validDays: priceItem.validDays || 0,
      amount,
      currency: "IDR",
      status: "pending",
      paymentMethod: "midtrans",
      dueDate,
      midtransOrderId: orderId,
      ...(classTermId ? {classTermId} : {}),
      ...(classDay ? {classDay, classDayLabel} : {}),
      createdBy: auth.uid,
      createdByRole: callerRole,
      selfPurchase,
      ...(selfPurchase ? {acceptedTerms: true, termsVersion: payments.TERMS_VERSION} : {}),
      createdAt: FieldValue.serverTimestamp(),
    });

    // Call Midtrans Snap.
    const serverKey = MIDTRANS_SERVER_KEY.value();
    const authHeader =
      "Basic " + Buffer.from(`${serverKey}:`).toString("base64");

    let snapToken = null;
    let redirectUrl = null;
    try {
      // On the emulator the flow test answers Snap with a local stub.
      const snapUrl = process.env.FUNCTIONS_EMULATOR === "true" &&
        process.env.MIDTRANS_SNAP_URL_EMULATOR ?
        process.env.MIDTRANS_SNAP_URL_EMULATOR : MIDTRANS_SNAP_URL;
      const res = await fetch(snapUrl, {
        method: "POST",
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": authHeader,
          // 2026-12-11 (docs/STAGING.md, part B): the sandbox account's
          // dashboard address points at the live webhook; a staging
          // project names its own for each payment instead.
          ...payments.notificationOverride(process.env.GCLOUD_PROJECT),
        },
        body: JSON.stringify({
          transaction_details: {
            order_id: orderId,
            gross_amount: amount,
          },
          item_details: [
            {
              id: priceItem.id,
              price: amount,
              quantity: 1,
              name: priceItem.name.slice(0, 50),
            },
          ],
          customer_details: {
            first_name: studentName,
            email: student.email || undefined,
          },
        }),
      });

      const body = await res.json();
      if (!res.ok) {
        logger.error("createInvoice: Midtrans error", body);
        throw new HttpsError(
          "internal",
          "Payment provider rejected the request.",
        );
      }
      snapToken = body.token || null;
      redirectUrl = body.redirect_url || null;

      await invoiceRef.update({
        snapToken,
        redirectUrl,
      });
    } catch (err) {
      // Snap creation failed — remove the dangling pending invoice so the
      // student isn't left with an unpayable (no redirectUrl) invoice.
      await invoiceRef.delete().catch(() => {});
      if (err instanceof HttpsError) throw err;
      logger.error("createInvoice: Snap request failed", err);
      throw new HttpsError("internal", "Could not reach the payment provider.");
    }

    await writeAudit({
      action: "invoice.created",
      actorId: auth.uid,
      actorName: caller.name || caller.nameIndonesian || "Staff",
      targetType: "invoice",
      targetId: invoiceRef.id,
      detail:
        `${orderId} · ${description} · Rp ${amount} for ${studentName}` +
        (selfPurchase ? ` (bought in the app by the ${buyer === "self" ? "student" : "parent"})` : ""),
    });

    return {invoiceId: invoiceRef.id, snapToken, redirectUrl};
  },
);

/**
 * Owner 2026-12-01: the New voucher form asks here for its code (staff), so
 * hand-made vouchers share the same counter as the ones made on payment.
 */
exports.reserveVoucherCode = onCall(async (request) => {
  await requireStaff(request);
  const code = await db.runTransaction((tx) => nextVoucherCode(tx));
  return {code};
});

exports.discardInvoice = onCall(async (request) => {
  const {uid, profile} = await requireAdmin(request);
  const data = request.data || {};
  const invoiceId = String(data.invoiceId || "").trim();
  const restore = data.restore === true;
  const reason = String(data.reason || "").trim().slice(0, 300);
  if (!invoiceId) throw new HttpsError("invalid-argument", "invoiceId is required.");
  const ref = db.collection(INVOICES).doc(invoiceId);
  const out = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError("not-found", "Invoice not found.");
    const inv = snap.data() || {};
    const refusal = payments.discardRefusal(inv, restore, reason);
    if (refusal) {
      throw new HttpsError("failed-precondition", DISCARD_MESSAGES[refusal], {reason: refusal});
    }
    const now = FieldValue.serverTimestamp();
    if (restore) {
      tx.update(ref, {status: inv.statusBeforeDiscard || "pending", restoredAt: now,
        restoredBy: uid, updatedAt: now});
      return {inv, term: null};
    }
    // Owner 2026-12-01: the invoice's voucher (if any, same student) goes too.
    let termSnap = await linkedTermSnap(tx, inv, invoiceId);
    if (termSnap && termSnap.exists &&
        (termSnap.data() || {}).studentId !== inv.studentId) termSnap = null;
    const {term} = removeVoucherWithInvoice(tx, {termSnap, invoiceSnap: snap, reason, uid, profile});
    return {inv, term};
  });
  const inv = out.inv;
  await writeAudit({action: restore ? "invoice.restore" : "invoice.discard", actorId: uid,
    actorName: latinName(profile), targetType: "invoice", targetId: invoiceId,
    detail: `${inv.invoiceNumber || invoiceId} · ${inv.amount || 0}` + (reason ? ` · ${reason}` : "") +
      (out.term ? ` · voucher ${out.term.voucherCode || "—"} deleted` : "")});
  return {
    status: restore ? (inv.statusBeforeDiscard || "pending") : "discarded",
    voucherDeleted: !!out.term,
  };
});

/**
 * Owner 2026-12-01: deleting a voucher also discards the invoice it came from
 * (kept on the Discarded list with the reason). Refused while a session of
 * the voucher is used or booked. Teachers (student page) may delete a voucher
 * whose invoice is not paid; a paid one is the admin's.
 */
exports.deleteVoucher = onCall(async (request) => {
  const {uid, profile} = await requireStaff(request);
  const data = request.data || {};
  const termId = String(data.termId || "").trim();
  const reason = String(data.reason || "").trim().slice(0, 300);
  if (!termId) throw new HttpsError("invalid-argument", "termId is required.");
  if (!reason) throw new HttpsError("failed-precondition", DISCARD_MESSAGES.reason, {reason: "reason"});
  const termRef = db.collection(CLASS_TERMS).doc(termId);
  const out = await db.runTransaction(async (tx) => {
    const termSnap = await tx.get(termRef);
    if (!termSnap.exists) throw new HttpsError("not-found", "Voucher not found.");
    const term = termSnap.data() || {};
    let invoiceSnap = null;
    const sourceId = String(term.sourceInvoiceId || "").trim();
    if (sourceId) {
      invoiceSnap = await tx.get(db.collection(INVOICES).doc(sourceId));
    } else {
      const q = await tx.get(db.collection(INVOICES).where("classTermId", "==", termId).limit(1));
      invoiceSnap = q.empty ? null : q.docs[0];
    }
    if (invoiceSnap && (!invoiceSnap.exists ||
        (invoiceSnap.data() || {}).studentId !== term.studentId)) invoiceSnap = null;
    const paid = invoiceSnap && (invoiceSnap.data() || {}).status === "paid";
    if (profile.role !== "admin" && (paid || term.paidAt)) {
      throw new HttpsError("permission-denied", "Only an admin can delete a paid voucher.");
    }
    return removeVoucherWithInvoice(tx, {termSnap, invoiceSnap, reason, uid, profile});
  });
  await writeAudit({action: "voucher.delete", actorId: uid, actorName: latinName(profile),
    targetType: "voucher", targetId: termId,
    detail: `${(out.term || {}).voucherCode || "—"} · ${reason}` +
      (out.inv ? ` · invoice ${out.inv.invoiceNumber || ""} discarded` : "")});
  return {ok: true, invoiceDiscarded: !!out.inv && out.inv.status !== "discarded"};
});

exports.markInvoicePaid = onCall(async (request) => {
  const auth = request.auth;
  if (!auth) {
    throw new HttpsError("unauthenticated", "Sign in first.");
  }
  const callerSnap = await db.collection(USERS).doc(auth.uid).get();
  const caller = callerSnap.exists ? callerSnap.data() : {};
  if (!caller || caller.role !== "admin" || caller.active === false) {
    throw new HttpsError(
        "permission-denied", "Only admins can record payments.",
    );
  }
  const data = request.data || {};
  const invoiceId = String(data.invoiceId || "").trim();
  const method = data.method === "transfer" ? "transfer" : "cash";
  const note = String(data.note || "").trim().slice(0, 200);
  if (!invoiceId) {
    throw new HttpsError("invalid-argument", "invoiceId is required.");
  }
  // Owner 2026-11-26: every cash or transfer payment keeps a photo (the
  // receipt or the transfer screenshot), uploaded first by the admin to
  // payment_proofs/{invoiceId}/.
  const proofPath = String(data.proofPath || "").trim();
  if (!proofPath.startsWith(`${PAYMENT_PROOFS}/${invoiceId}/`) ||
      proofPath.includes("..")) {
    throw new HttpsError("invalid-argument", "Add a photo of the payment first.");
  }
  const [proofExists] = await getStorage().bucket().file(proofPath).exists();
  if (!proofExists) {
    throw new HttpsError("failed-precondition", "The payment photo was not uploaded. Try again.");
  }

  const invoiceRef = db.collection(INVOICES).doc(invoiceId);
  const pricing = await loadPricing();
  const {termValidDays} = pricing;
  let credited = null;
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(invoiceRef);
    if (!snap.exists) {
      throw new HttpsError("not-found", "Invoice not found.");
    }
    const invoice = snap.data() || {};
    if (invoice.status && invoice.status !== "pending") {
      throw new HttpsError(
          "failed-precondition",
          `This invoice is already ${invoice.status}.`,
      );
    }
    const termSnap = await linkedTermSnap(tx, invoice, invoiceId);
    const code = opensVoucher(invoice, termSnap) ? await nextVoucherCode(tx) : null;
    tx.update(invoiceRef, {
      status: "paid",
      paidAt: FieldValue.serverTimestamp(),
      paymentMethod: method,
      paidBy: auth.uid,
      proofPath,
      ...(note ? {note} : {}),
    });
    credited = creditPaidInvoice(
        tx, invoiceRef, withPriceItem({...invoice, paymentMethod: method}, pricing),
        termValidDays, termSnap, code,
    );
  });

  if (credited) {
    await notifyInvoicePaid(credited.invoice, credited.packageSize);
    await writeAudit({
      action: "invoice.paid",
      actorId: auth.uid,
      actorName: caller.name || caller.nameIndonesian || "Admin",
      targetType: "invoice",
      targetId: invoiceId,
      detail: `${paidAuditDetail(credited, invoiceId)} (${method})`,
    });
  }
  return {ok: true};
});

/**
 * Midtrans notification webhook. Verifies the signature, maps the transaction
 * status, and on "paid" credits sessions to student_class_terms + notifies.
 * Idempotent: repeat notifications for an already-final invoice are ignored.
 *
 * Register this URL in the Midtrans dashboard after deploy.
 */
exports.midtransNotification = onRequest(
  {secrets: [MIDTRANS_SERVER_KEY]},
  async (req, res) => {
    if (req.method !== "POST") {
      res.status(405).send("Method Not Allowed");
      return;
    }

    const body = req.body || {};
    const orderId = body.order_id;
    const statusCode = body.status_code;
    const grossAmount = body.gross_amount;
    const signatureKey = body.signature_key;

    if (!orderId || !statusCode || !grossAmount || !signatureKey) {
      res.status(400).send("Missing fields");
      return;
    }

    const serverKey = MIDTRANS_SERVER_KEY.value();
    if (!payments.signatureOk(signatureKey, orderId, statusCode, grossAmount, serverKey)) {
      logger.warn("midtransNotification: bad signature", {orderId});
      res.status(403).send("Invalid signature");
      return;
    }

    const newStatus = payments.invoiceStatusFor(
      body.transaction_status,
      body.fraud_status,
    );
    if (!newStatus) {
      res.status(200).send("OK (no status change)");
      return;
    }

    const query = await db
      .collection(INVOICES)
      .where("midtransOrderId", "==", orderId)
      .limit(1)
      .get();
    if (query.empty) {
      logger.warn("midtransNotification: unknown order", {orderId});
      res.status(200).send("OK (unknown order)");
      return;
    }

    const invoiceRef = query.docs[0].ref;

    // Flip pending -> final AND (on paid) create the session package in ONE
    // atomic transaction. This prevents both double-crediting (a duplicate /
    // concurrent notification hits the idempotency guard) and paid-but-
    // uncredited invoices (a transient failure after marking paid). Only the
    // transaction that performs the flip returns the payload to notify.
    let credited = null;
    let amountMismatch = false;
    let paidAfterDiscard = false;
    const pricing = await loadPricing();
    const {termValidDays} = pricing;
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(invoiceRef);
      const invoice = snap.data() || {};
      const decision = payments.creditDecision(invoice, newStatus, grossAmount);
      paidAfterDiscard = invoice.status === "discarded" && decision === "credit";
      // Idempotent — don't reprocess a final invoice (MT-03).
      if (decision === "ignore-final" || decision === "no-change") return;
      // A settlement for a different amount than the invoice is not
      // credited; it stays pending for the admin to look at.
      if (decision === "amount-mismatch") {
        amountMismatch = true;
        return;
      }
      const termSnap = newStatus === "paid" ?
        await linkedTermSnap(tx, invoice, invoiceRef.id) : null;
      const code = newStatus === "paid" && opensVoucher(invoice, termSnap) ?
        await nextVoucherCode(tx) : null;
      tx.update(invoiceRef, {
        status: newStatus,
        ...(newStatus === "paid" ? {paidAt: FieldValue.serverTimestamp()} : {}),
      });
      if (newStatus !== "paid") return;
      credited = creditPaidInvoice(
          tx, invoiceRef, withPriceItem(invoice, pricing), termValidDays, termSnap, code,
      );
    });
    if (amountMismatch) {
      logger.error("midtransNotification: amount mismatch, not credited", {
        orderId, grossAmount,
      });
      res.status(200).send("OK (amount mismatch, left pending)");
      return;
    }

    if (credited) {
      // Best-effort — the sessions are already credited atomically above.
      await notifyInvoicePaid(credited.invoice, credited.packageSize);
      if (paidAfterDiscard) {
        // Owner 2026-11-24: the buyer paid an invoice the admin had discarded.
        await db.collection(NOTIFICATIONS).add({kind: "session",
          title: "A discarded invoice was paid",
          body: `${credited.invoice.invoiceNumber || orderId} was paid through Midtrans after it ` +
            "was discarded. The sessions were credited; check it on Invoices.",
          titleId: "Tagihan yang dibatalkan ternyata dibayar",
          bodyId: `${credited.invoice.invoiceNumber || orderId} dibayar lewat Midtrans setelah ` +
            "dibatalkan. Sesinya sudah ditambahkan; periksa di Pembayaran.",
          forRole: "admin", userId: "", targetRoute: "/admin", read: false,
          createdAt: FieldValue.serverTimestamp()});
      }
      await writeAudit({
        action: "invoice.paid",
        actorId: "system",
        actorName: "Midtrans",
        targetType: "invoice",
        targetId: invoiceRef.id,
        detail: paidAuditDetail(credited, orderId),
      });
    }

    res.status(200).send("OK");
  },
);

exports.expireVouchers = scheduledJob("expireVouchers", 
    {schedule: "every day 00:30", timeZone: "Asia/Jakarta"},
    async () => {
      await expireVouchersNow();
    },
);

/**
 * Admin (VC-05): every term's `sessionsUsed` against the ledger's session
 * entries that deducted, and `sessionsBooked` against the open bookings.
 */
exports.reconcileVouchers = onCall({timeoutSeconds: 300}, async (request) => {
  await requireAdmin(request);
  const [terms, ledger, atts] = await Promise.all([
    db.collection(CLASS_TERMS).get(),
    db.collection(VOUCHER_HISTORY).where("kind", "==", "session").get(),
    db.collection("attendance").where("booked", "==", true).get(),
  ]);
  const used = {};
  for (const d of ledger.docs) {
    const e = d.data() || {};
    if (Number(e.sessions) < 0 && e.termId) used[e.termId] = (used[e.termId] || 0) + 1;
  }
  const open = {};
  for (const d of atts.docs) {
    const a = d.data() || {};
    if (a.sessionCredited !== true && a.closed !== true && a.status !== "cancelled" &&
      a.classTermId) {
      open[a.classTermId] = (open[a.classTermId] || 0) + 1;
    }
  }
  const mismatches = [];
  for (const d of terms.docs) {
    const t = d.data() || {};
    // Only vouchers that go through the ledger (Build 7 onward) are checked.
    if (!used[d.id] && !open[d.id] && !(Number(t.sessionsBooked) > 0)) continue;
    // Usage from before the ledger (Build 7) is not checked.
    const base = t.ledgerBaseUsed === undefined ?
      (used[d.id] ? 0 : Number(t.sessionsUsed) || 0) : Number(t.ledgerBaseUsed) || 0;
    const m = tday.reconcileTerm({...t, sessionsUsed: (Number(t.sessionsUsed) || 0) - base},
        used[d.id] || 0, open[d.id] || 0);
    if (m.length) mismatches.push({termId: d.id, studentId: t.studentId || "", problems: m});
  }
  return {checked: terms.size, mismatches};
});

/**
 * Owner 2026-12-11: the admin corrects a voucher's class history.
 * `remove`: a class charged by mistake comes off the voucher (one session
 * back; the attendance record is cancelled; the ledger entry stays, marked
 * removed with the reason). `add`: a class the student took (today or
 * earlier) is charged to this voucher (one session used; the attendance
 * record is made or closed). One transaction; audit-logged.
 * data: {action: 'remove'|'add', termId, sessionId, reason, status?: 'hadir'|'alpa'}
 */
exports.editVoucherHistory = onCall(async (request) => {
  const {uid, profile} = await requireAdmin(request);
  const data = request.data || {};
  const action = String(data.action || "");
  const termId = String(data.termId || "").trim();
  const sessionId = String(data.sessionId || "").trim();
  const reason = vhist.cleanReason(data.reason);
  const status = String(data.status || "hadir");
  const bad = (id) => !id || id.includes("/") || id.length > 200;
  if (!["remove", "add"].includes(action) || bad(termId) || bad(sessionId)) {
    throw new HttpsError("invalid-argument", "Pick a voucher and a class.", {reason: "input"});
  }
  if (!reason) {
    throw new HttpsError("invalid-argument", "Give a reason.", {reason: "reason"});
  }
  const termRef = db.collection(CLASS_TERMS).doc(termId);
  const first = await termRef.get();
  if (!first.exists) {
    throw new HttpsError("not-found", "Voucher not found.", {reason: "no_voucher"});
  }
  const studentId = String((first.data() || {}).studentId || "");
  if (!studentId) {
    throw new HttpsError("failed-precondition", "The voucher has no student.",
        {reason: "no_student"});
  }
  const entryRef = db.collection(VOUCHER_HISTORY).doc(`${sessionId}_${studentId}`);
  const sessionRef = db.collection(CLASS_SESSIONS).doc(sessionId);
  // Bookings use `{sessionId}_{studentId}`; older joins have other ids.
  const found = await db.collection("attendance").where("sessionId", "==", sessionId)
      .where("studentId", "==", studentId).limit(1).get();
  const attRef = found.empty ? db.collection("attendance").doc(`${sessionId}_${studentId}`) :
    found.docs[0].ref;
  const actorName = latinName(profile) || "Admin";
  const today = payments.jakartaDate(Date.now());
  const result = await db.runTransaction(async (tx) => {
    const [tSnap, eSnap, aSnap, sSnap, uSnap] = await Promise.all([tx.get(termRef),
      tx.get(entryRef), tx.get(attRef), tx.get(sessionRef),
      tx.get(db.collection(USERS).doc(studentId))]);
    const term = tSnap.exists ? tSnap.data() || {} : null;
    const att = aSnap.exists ? aSnap.data() || {} : null;
    const session = sSnap.exists ? sSnap.data() || {} : null;
    const recapRef = session && session.teacherId ? db.collection(TEACHER_RECAPS)
        .doc(`${session.teacherId}_${tday.monthKey(session.sessionDate)}`) : null;
    const recap = recapRef ? await tx.get(recapRef) : null;
    if (action === "remove") {
      const entry = vhist.entryOrLegacy(eSnap.exists ? eSnap.data() || {} : null, att, termId);
      const plan = vhist.removalPlan(term, entry, termId);
      if (plan.reason) {
        throw new HttpsError("failed-precondition", `Cannot remove: ${plan.reason}.`,
            {reason: plan.reason});
      }
      // The class that started the 2 months: the next one starts them.
      const entries = plan.charged && term.firstClassId === sessionId ?
        (await tx.get(db.collection(VOUCHER_HISTORY).where("termId", "==", termId))).docs
            .map((d) => d.data() || {}) : [];
      if (plan.termUpdate) {
        tx.update(termRef, {...plan.termUpdate,
          ...payments.restartPatch(term, entries, sessionId)});
      }
      tx.set(entryRef, {
        kind: "session", studentId, termId, sessionId,
        sessionDate: (session && session.sessionDate) || (att && att.sessionDate) || "",
        status: entry.status || "", sessions: 0, removed: true,
        removedSessions: Number(entry.sessions) || 0, removedReason: reason,
        removedBy: uid, removedByName: actorName, removedAt: FieldValue.serverTimestamp(),
        ...(eSnap.exists ? {} : {date: FieldValue.serverTimestamp(), legacy: true}),
      }, {merge: true});
      if (att) {
        tx.update(attRef, {sessionCredited: false, status: "cancelled", attended: false,
          removedFromVoucher: true});
      }
      if (plan.charged && recap && recap.exists) {
        tx.update(recapRef, {students: FieldValue.increment(-1)});
      }
      return {action, charged: plan.charged};
    }
    // PLAN review 2026-12-11: a class charged before the ledger has no
    // entry but is charged all the same (to the voucher on its record).
    const entry = vhist.entryOrLegacy(eSnap.exists ? eSnap.data() || {} : null, att,
        (att && att.classTermId) || "");
    const plan = vhist.additionPlan(term, entry, session, status, today);
    if (plan.reason) {
      throw new HttpsError("failed-precondition", `Cannot add: ${plan.reason}.`,
          {reason: plan.reason, otherTermId: plan.otherTermId || ""});
    }
    tx.update(termRef, {...plan.termUpdate, ...(status === "hadir" ?
      payments.firstClassPatch(term, session.sessionDate, sessionId) : {})});
    // Merge: a line removed before keeps its removal reason (history).
    tx.set(entryRef, {
      ...vhist.addedEntryFields({studentId, termId, sessionId,
        sessionDate: session.sessionDate, status, uid, name: actorName, reason}),
      date: FieldValue.serverTimestamp(),
    }, {merge: true});
    const user = uSnap.exists ? uSnap.data() || {} : {};
    if (att) {
      tx.update(attRef, {attendanceStatus: status, attended: status === "hadir",
        sessionCredited: true, closed: true, classTermId: termId,
        status: FieldValue.delete(), removedFromVoucher: FieldValue.delete(),
        removedAtClose: FieldValue.delete()});
    } else {
      tx.set(attRef, {
        sessionId, studentId, teacherId: session.teacherId || "",
        sessionDate: session.sessionDate || "", sessionTitle: session.sessionTitle || "",
        startMinutes: Number(session.startMinutes) || 0,
        endMinutes: Number(session.endMinutes) || 0,
        attended: status === "hadir", booked: false, joinedBy: "admin",
        attendanceStatus: status, studentName: latinName(user),
        studentNameChinese: String(user.nameChinese || "").trim(),
        classTermId: termId, sessionCredited: true, closed: true,
        joinedAt: FieldValue.serverTimestamp(),
      });
    }
    if (recap && recap.exists) tx.update(recapRef, {students: FieldValue.increment(1)});
    return {action, charged: true};
  });
  const code = (first.data() || {}).voucherCode || termId;
  await writeAudit({
    action: action === "remove" ? "voucher_class_removed" : "voucher_class_added",
    actorId: uid, actorName, targetType: "voucher", targetId: termId,
    detail: `${code}: ${sessionId} (${reason})`,
  });
  return result;
});
