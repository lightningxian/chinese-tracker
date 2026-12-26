// Review 2026-12-09: everything index.js used to hold except the Cloud
// Functions themselves (setup, constants, helpers). The functions are in
// handlers/*.js by topic; index.js re-exports them.
const crypto = require("crypto");
const {initializeApp} = require("firebase-admin/app");
const {getAuth} = require("firebase-admin/auth");
const {getFirestore, FieldValue, Timestamp} = require("firebase-admin/firestore");
const {getMessaging} = require("firebase-admin/messaging");
const {getStorage} = require("firebase-admin/storage");
const {onCall, onRequest, HttpsError} = require("firebase-functions/v2/https");
const {onDocumentCreated, onDocumentUpdated, onDocumentWritten} =
  require("firebase-functions/v2/firestore");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const health = require("./health");
const {defineSecret} = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const play = require("./exercise_play");
const reminders = require("./reminders");
const {clientAddress} = require("./client_ip");

initializeApp();
const db = getFirestore();

const LINK_CODES = "teacher_link_codes";
const USERS = "users";
const NOTIFICATIONS = "notifications";
const EXERCISE_RESULTS = "exercise_results";
const EXERCISE_ATTEMPTS = "exercise_attempts";
// Owner 2026-12-22 (functions write): the answers and keys of a result, the
// student's "My mistakes" list and its open round.
const EXERCISE_ANSWERS = "exercise_answers";
const EXERCISE_MISTAKES = "exercise_mistakes";
const MISTAKE_SESSIONS = "mistake_sessions";
const RATE_LIMITS = "rate_limits";
const EXERCISES = "exercises";
const INVOICES = "invoices";
const CLASS_TERMS = "student_class_terms";
const AUDIT_LOGS = "audit_logs";
// Accounts whose traces are gone (functions only): `{at}`, id = the uid.
const DELETED_ACCOUNTS = "deleted_accounts";
const QUESTION_BANK = "question_bank";
const EXERCISE_ASSIGNMENTS = "exercise_assignments";
const STUDENT_PROGRESS = "student_progress";
const PUSH_TOKENS = "push_tokens";
// Owner 2026-12-02: the centre's own address (easy-study.id). The old
// chinese-tracker.web.app address keeps working.
const APP_URL = "https://easy-study.id";

// Midtrans Server Key lives ONLY here (never in the Flutter app or git).
// Set with: firebase functions:secrets:set MIDTRANS_SERVER_KEY
const MIDTRANS_SERVER_KEY = defineSecret("MIDTRANS_SERVER_KEY");

// Sandbox by default. Point at production only when going live.
const MIDTRANS_SNAP_URL =
  "https://app.sandbox.midtrans.com/snap/v1/transactions";

// The Price list and term validity live in Firestore `settings/pricing`,
// edited by admins in the app (Payments → Price list). `items` is the source
// of truth; the four legacy fields are read when `items` is missing. These are
// the fallbacks (course flyer, Oct 2026). The invoice amount is always derived
// server-side; a client value is ignored.
const DEFAULT_PRICE_ITEMS = [
  {id: "registration", name: "Registration (one-time)", nameChinese: "报名费",
    price: 100000, kind: "registration", sessions: 0, validDays: 0},
  {id: "package8", name: "8 class sessions", nameChinese: "8次课程", price: 2450000,
    kind: "sessions", sessions: 8, validDays: 60},
  {id: "package16", name: "16 class sessions", nameChinese: "16次课程", price: 3950000,
    kind: "sessions", sessions: 16, validDays: 60},
  {id: "book", name: "HSK materials & book", nameChinese: "HSK教材费", price: 250000,
    kind: "book", sessions: 0, validDays: 0},
];
const DEFAULT_TERM_VALID_DAYS = 60;
const SETTINGS = "settings";
// Build 5: the voucher ledger (purchase and expiry entries).
const VOUCHER_HISTORY = "voucher_history";
const payments = require("./payments");

async function loadPricing() {
  const snap = await db.collection(SETTINGS).doc("pricing").get();
  const data = snap.exists ? snap.data() || {} : {};
  const positiveInt = (v, fallback) =>
    Number.isInteger(Number(v)) && Number(v) > 0 ? Number(v) : fallback;
  let items = Array.isArray(data.items) ?
    data.items
        .filter((it) => it && it.id && positiveInt(it.price, 0) > 0)
        .map((it) => payments.cleanPriceItem(it)) :
    [];
  if (items.length === 0) {
    const legacy = {
      package8: positiveInt(data.package8, 2450000),
      package16: positiveInt(data.package16, 3950000),
      book: positiveInt(data.book, 250000),
      registration: positiveInt(data.registration, 100000),
    };
    items = DEFAULT_PRICE_ITEMS.map((it) => ({...it, price: legacy[it.id]}));
  }
  return {
    items,
    termValidDays: positiveInt(data.termValidDays, DEFAULT_TERM_VALID_DAYS),
  };
}

// Resolve the price-list row for an invoice request. New clients send
// `priceItemId`; older ones send `item` + `packageSize`.
function findPriceItem(pricing, {priceItemId, item, packageSize}) {
  if (priceItemId) {
    return pricing.items.find((it) => it.id === priceItemId) || null;
  }
  if (item === BOOK_ITEM) {
    return pricing.items.find((it) => it.kind === "book") || null;
  }
  const n = Number(packageSize);
  return pricing.items.find(
      (it) => it.kind === "sessions" && it.sessions === n,
  ) || null;
}

// Non-session item. "book" = HSK materials and textbook. Paying a book
// invoice credits no sessions.
const BOOK_ITEM = "book";
const BOOK_DESCRIPTION = "HSK materials and book";
const BOOK_DESCRIPTION_ID = "materi dan buku HSK";

// Worksheet import runs locally in the Flutter web app (Tesseract.js + PDF/Word
// parsers). No cloud AI or API keys are required for teachers.

function normalizeCode(raw) {
  return String(raw || "").trim().toUpperCase();
}

/**
 * Append an entry to the append-only audit log, or throw: for an action that
 * may not happen without its entry (viewing as a real person). All writes are
 * via the admin SDK (clients can't create/read-write audit_logs; only admins
 * read).
 */
async function requireAudit(entry) {
  await db.collection(AUDIT_LOGS).add({
    action: entry.action,
    actorId: entry.actorId || "system",
    actorName: entry.actorName || "System",
    targetType: entry.targetType || null,
    targetId: entry.targetId || null,
    detail: entry.detail || "",
    createdAt: FieldValue.serverTimestamp(),
  });
}

/**
 * [requireAudit], best-effort: a logging failure must never break the action
 * being audited.
 */
async function writeAudit(entry) {
  try {
    await requireAudit(entry);
  } catch (err) {
    logger.error("writeAudit failed", err);
  }
}

/** "Due today" reminders of assignments (the job's first half). */
async function assignmentReminders() {
  {
    const now = Date.now();
    const windowMs = 24 * 60 * 60 * 1000;
    const todayKey = reminders.jakartaDateKey(now);
    const snap = await db.collection(EXERCISE_ASSIGNMENTS)
        .where("dueDate", ">=", Timestamp.fromMillis(now))
        .where("dueDate", "<=", Timestamp.fromMillis(now + windowMs))
        .limit(500)
        .get();
    const candidates = reminders.dueSoon(
        snap.docs.map((d) => {
          const a = d.data() || {};
          return {
            id: d.id,
            ref: d.ref,
            studentId: String(a.studentId || ""),
            exerciseId: String(a.exerciseId || ""),
            dueMillis: a.dueDate && typeof a.dueDate.toMillis === "function" ?
              a.dueDate.toMillis() : NaN,
            reminderSentOn: a.reminderSentOn,
          };
        }),
        now, windowMs, todayKey,
    );
    if (!candidates.length) {
      logger.info("dailyReminders: nothing due");
      return;
    }

    const titles = new Map();
    let sent = 0;
    const batch = db.batch();
    for (const a of candidates) {
      if (!a.studentId || !a.exerciseId) continue;
      const done = await db.collection(EXERCISE_RESULTS)
          .where("studentId", "==", a.studentId)
          .where("exerciseId", "==", a.exerciseId)
          .limit(1).get();
      if (!done.empty) continue;
      if (!titles.has(a.exerciseId)) {
        const ex = await db.collection(EXERCISES).doc(a.exerciseId).get();
        titles.set(a.exerciseId, ex.exists ? (ex.data() || {}).title || "" : "");
      }
      const text = reminders.reminderText(titles.get(a.exerciseId), a.dueMillis, now);
      batch.set(db.collection(NOTIFICATIONS).doc(), {
        kind: "reminder",
        ...text,
        forRole: "student",
        userId: a.studentId,
        targetRoute: "/student",
        read: false,
        createdAt: FieldValue.serverTimestamp(),
      });
      batch.update(a.ref, {reminderSentOn: todayKey});
      sent++;
      if (sent >= 200) break; // batch limit headroom; the rest tomorrow
    }
    if (sent) await batch.commit();
    logger.info(`dailyReminders: ${sent} reminders written`);
  }
}

/**
 * Inside a transaction that just flipped `invoiceRef` to paid: give the
 * student what the invoice is for. A sessions invoice linked to an existing
 * term (`classTermId`, teacher added the term first) marks that term paid;
 * otherwise a new term is created. Book / registration / other credit nothing.
 * Returns what was credited, for the notification and the audit line.
 */
function creditPaidInvoice(tx, invoiceRef, invoice, termValidDays, termSnap, voucherCode) {
  const sessions = Number(invoice.sessions);
  const credits = invoice.kind === "sessions" ?
    sessions > 0 :
    (invoice.item !== BOOK_ITEM && Number(invoice.packageSize) > 0);
  const packageSize = invoice.kind === "sessions" ?
    sessions :
    Number(invoice.packageSize) || 0;
  if (!credits || !invoice.studentId) {
    return {invoice, packageSize: 0, book: true};
  }
  // The linked term was read by the caller before the first write (Firestore
  // transactions read first). A term that was deleted meanwhile, or that
  // belongs to another student, is ignored and a fresh term is created, so a
  // settled payment never fails to credit.
  if (termSnap && termSnap.exists &&
      (termSnap.data() || {}).studentId === invoice.studentId) {
    tx.update(termSnap.ref, {
      sourceInvoiceId: invoiceRef.id,
      paidAt: FieldValue.serverTimestamp(),
    });
    return {invoice, packageSize, existingTerm: true};
  }
  const start = payments.jakartaDate(Date.now());
  const validDays = Number(invoice.validDays) > 0 ? Number(invoice.validDays) : termValidDays;
  const termRef = db.collection(CLASS_TERMS).doc();
  tx.set(termRef, {
    studentId: invoice.studentId,
    packageSize,
    sessionsRemaining: packageSize,
    sessionsUsed: 0,
    // Build 6 counts bookings here.
    sessionsBooked: 0,
    status: "active",
    startDate: start,
    // Owner 2026-12-14: no deadline until the first class the student
    // attends (closeSession sets it, payments.firstClassPatch).
    deadlineDate: "",
    validDays,
    nameChinese: invoice.nameChinese || "",
    priceItemId: invoice.priceItemId || "",
    // Follow-up 2026-11-23: the class day picked in the buy sheet.
    ...(invoice.classDay ? {classDay: invoice.classDay} : {}),
    source: invoice.selfPurchase === true ? "app" :
      (invoice.paymentMethod === "midtrans" ? "midtrans" : invoice.paymentMethod || "admin"),
    sourceInvoiceId: invoiceRef.id,
    // Owner 2026-11-26: a voucher made on payment has a code like the ones
    // the admin makes by hand (yyyy_MM_NNN), instead of none.
    ...(voucherCode ? {voucherCode} : {}),
    createdBy: invoice.paymentMethod === "midtrans" ? "midtrans" : "admin",
    purchasedAt: FieldValue.serverTimestamp(),
    createdAt: FieldValue.serverTimestamp(),
  });
  // Build 5: the voucher ledger (one purchase entry per invoice).
  tx.set(db.collection(VOUCHER_HISTORY).doc(`${invoiceRef.id}_purchase`), {
    kind: "purchase",
    studentId: invoice.studentId,
    termId: termRef.id,
    invoiceId: invoiceRef.id,
    sessions: packageSize,
    nameChinese: invoice.nameChinese || "",
    amount: Number(invoice.amount) || 0,
    method: invoice.paymentMethod || "",
    date: FieldValue.serverTimestamp(),
  });
  return {invoice, packageSize};
}

/**
 * An invoice with its Price list row's Chinese name and validity filled in
 * (invoices made by staff before Build 5 carry neither).
 */
function withPriceItem(invoice, pricing) {
  const item = pricing.items.find((it) => it.id === invoice.priceItemId);
  if (!item) return invoice;
  return {
    ...invoice,
    nameChinese: invoice.nameChinese || item.nameChinese || "",
    validDays: Number(invoice.validDays) > 0 ? invoice.validDays : item.validDays || 0,
  };
}

/**
 * The voucher an invoice is linked to, read inside the transaction: the
 * invoice's `classTermId` (a teacher added the term first), or a voucher
 * that names this invoice as its `sourceInvoiceId` (the admin's New voucher
 * form picked the invoice while it was still pending). Owner 2026-11-26: the
 * second case used to be missed, so paying the invoice made a second voucher.
 */
async function linkedTermSnap(tx, invoice, invoiceId) {
  const id = String(invoice.classTermId || "").trim();
  if (id) return tx.get(db.collection(CLASS_TERMS).doc(id));
  if (!invoiceId) return null;
  const q = await tx.get(db.collection(CLASS_TERMS)
      .where("sourceInvoiceId", "==", invoiceId).limit(1));
  return q.empty ? null : q.docs[0];
}

/** Owner 2026-12-01: one counter per month, so a code is never given twice. */
const VOUCHER_COUNTERS = "voucher_counters";

/**
 * The next voucher code for this month in Jakarta (`yyyy_MM_NNN`), inside
 * the transaction. Owner 2026-12-01: a monthly counter that only goes up
 * (`voucher_counters/{yyyy_MM}`, functions only), so a deleted voucher's code
 * is not given to the next one; it also looks at the highest code already
 * used, for vouchers made before the counter existed. Reads first, then
 * writes the counter: call it after the transaction's other reads.
 */
async function nextVoucherCode(tx) {
  const month = payments.jakartaDate(Date.now()).slice(0, 7).replace("-", "_");
  const prefix = month + "_";
  const counterRef = db.collection(VOUCHER_COUNTERS).doc(month);
  const counter = await tx.get(counterRef);
  const q = await tx.get(db.collection(CLASS_TERMS)
      .where("voucherCode", ">=", prefix)
      .where("voucherCode", "<", prefix + "\uf8ff")
      .orderBy("voucherCode", "desc").limit(1));
  const highest = q.empty ? "" : String((q.docs[0].data() || {}).voucherCode || "");
  const used = Math.max(
      counter.exists ? Number((counter.data() || {}).last) || 0 : 0,
      parseInt(highest.slice(prefix.length), 10) || 0,
  );
  const seq = used + 1;
  tx.set(counterRef, {last: seq, updatedAt: FieldValue.serverTimestamp()});
  return prefix + String(seq).padStart(3, "0");
}

/** Whether an invoice would open a new voucher when paid (no linked one). */
function opensVoucher(invoice, termSnap) {
  const credits = invoice.kind === "sessions" ?
    Number(invoice.sessions) > 0 :
    (invoice.item !== BOOK_ITEM && Number(invoice.packageSize) > 0);
  const linked = termSnap && termSnap.exists &&
    (termSnap.data() || {}).studentId === invoice.studentId;
  return credits && !!invoice.studentId && !linked;
}

/** Storage folder of the payment photos of one invoice (owner 2026-11-26). */
const PAYMENT_PROOFS = "payment_proofs";

function paidAuditDetail(credited, ref) {
  const inv = credited.invoice;
  const who = inv.studentName || inv.studentId;
  let what;
  if (credited.book) {
    what = `${inv.description || BOOK_DESCRIPTION} paid by ${who}`;
  } else if (credited.existingTerm) {
    what = `${credited.packageSize}-session voucher of ${who} marked paid`;
  } else {
    what = `${credited.packageSize} sessions credited to ${who}`;
  }
  return `${ref} · Rp ${inv.amount || 0} · ${what}`;
}

/**
 * Admin records a payment made by hand (cash or bank transfer at the centre).
 * Same crediting as the Midtrans webhook, in one transaction, idempotent.
 */
/**
 * Owner 2026-11-24: the admin removes an invoice that should not be paid
 * (a mistake, a duplicate, a cancelled purchase) with a reason. It is not
 * deleted: status `discarded`, kept with the reason on Invoices →
 * **Discarded invoices**, hidden from the student and the parent. `restore`
 * puts it back as it was. A paid invoice cannot be discarded.
 * data: {invoiceId, reason?, restore?}
 */
const DISCARD_MESSAGES = {
  "already": "This invoice is already discarded.",
  "reason": "Give a reason.",
  "not-discarded": "This invoice is not discarded.",
  "voucher-gone": "Its voucher was deleted with it, so it cannot be restored.",
  "used": "This voucher already has sessions used or booked, so it cannot be deleted.",
};

/**
 * Owner 2026-12-01: a voucher and its invoice go together. Inside the
 * caller's transaction (all reads done): deletes the voucher [termSnap] and
 * its purchase ledger entry, and puts the invoice (if any, and not already
 * discarded) on the Discarded list with the reason. Refused while a session
 * of the voucher is used or booked.
 */
function removeVoucherWithInvoice(tx, {termSnap, invoiceSnap, reason, uid, profile}) {
  const term = termSnap && termSnap.exists ? (termSnap.data() || {}) : null;
  if (term) {
    const refusal = payments.voucherRemovalRefusal(term);
    if (refusal) {
      throw new HttpsError("failed-precondition", DISCARD_MESSAGES[refusal], {reason: refusal});
    }
  }
  const inv = invoiceSnap && invoiceSnap.exists ? (invoiceSnap.data() || {}) : null;
  const now = FieldValue.serverTimestamp();
  if (inv && inv.status !== "discarded") {
    tx.update(invoiceSnap.ref, {
      status: "discarded", statusBeforeDiscard: inv.status || "pending",
      discardReason: reason, discardedBy: uid, discardedByName: latinName(profile),
      discardedAt: now, updatedAt: now,
      ...(term ? {
        voucherDeleted: true, deletedTermId: termSnap.id,
        deletedVoucherCode: term.voucherCode || "",
      } : {}),
    });
  }
  if (term) {
    tx.delete(termSnap.ref);
    if (invoiceSnap) {
      tx.delete(db.collection(VOUCHER_HISTORY).doc(`${invoiceSnap.id}_purchase`));
    }
  }
  return {term, inv};
}

/**
 * Notify the student + teacher that a payment landed. Best-effort only — the
 * session package is already credited atomically in the webhook transaction, so
 * a notification failure must never affect crediting.
 */
async function notifyInvoicePaid(invoice, packageSize) {
  try {
    const now = FieldValue.serverTimestamp();
    const batch = db.batch();
    const isBook = packageSize === 0;
    batch.set(db.collection(NOTIFICATIONS).doc(), {
      kind: "session",
      title: "Payment received",
      body: isBook ?
        `Your payment for ${BOOK_DESCRIPTION} was received.` :
        `${packageSize} sessions have been added to your account.`,
      titleId: "Pembayaran diterima",
      bodyId: isBook ?
        `Pembayaran Anda untuk ${BOOK_DESCRIPTION_ID} sudah diterima.` :
        `${packageSize} sesi sudah ditambahkan ke akun Anda.`,
      forRole: "student",
      userId: invoice.studentId,
      targetRoute: "/student",
      read: false,
      createdAt: now,
    });
    try {
      const s = await db.collection(USERS).doc(invoice.studentId).get();
      const parentUid = s.exists ? (s.data() || {}).linkedParentUid : "";
      if (parentUid) {
        batch.set(db.collection(NOTIFICATIONS).doc(), {
          kind: "session", title: "Payment received",
          body: isBook ? `${invoice.studentName || "Your child"}: payment received.` :
            `${packageSize} sessions were added for ${invoice.studentName || "your child"}.`,
          titleId: "Pembayaran diterima",
          bodyId: isBook ? `${invoice.studentName || "Anak Anda"}: pembayaran diterima.` :
            `${packageSize} sesi sudah ditambahkan untuk ${invoice.studentName || "anak Anda"}.`,
          forRole: "parent", userId: parentUid, targetRoute: "/parent",
          read: false, createdAt: now,
        });
      }
    } catch (err) {
      logger.warn("notifyInvoicePaid: parent", err);
    }
    if (invoice.teacherId) {
      batch.set(db.collection(NOTIFICATIONS).doc(), {
        kind: "session",
        title: "Invoice paid",
        body: isBook ?
          `${invoice.studentName || "A student"} paid for ${BOOK_DESCRIPTION}.` :
          `${invoice.studentName || "A student"} paid for a ${packageSize}-session package.`,
        titleId: "Tagihan dibayar",
        bodyId: `${invoice.studentName || "Seorang murid"} membayar ` +
          `${isBook ? BOOK_DESCRIPTION_ID : `paket ${packageSize} sesi`}.`,
        forRole: "teacher",
        userId: invoice.teacherId,
        targetRoute: "/teacher",
        read: false,
        createdAt: now,
      });
    }
    await batch.commit();
  } catch (err) {
    logger.error("notifyInvoicePaid failed", err);
  }
}

// ---------------------------------------------------------------------------
// Bank-based exercises ("packages"): the answer keys never reach the student.
// A package names worksheets (`bankSheets`) and single questions
// (`bankQuestionIds`) in `question_bank`; the student receives the questions
// without answers from startExercise; finishExercise checks every answer at
// once, writes the result and returns the review (each key) for the result
// page. Students cannot read `question_bank` themselves (rules: staff only).
// ---------------------------------------------------------------------------

/** Client address behind the Cloud Run proxy, for rate limiting only. */
function clientIp(request) {
  const raw = request.rawRequest || {};
  const fwd = raw.headers && raw.headers["x-forwarded-for"];
  const remote = raw.socket && raw.socket.remoteAddress;
  // 2026-12-09 (review): the first entry is typed by the caller; read the
  // address Google appended instead (functions/client_ip.js).
  return clientAddress(fwd, remote || raw.ip);
}

/**
 * At most `max` calls per `windowMs` per client for `bucket` (the public
 * code resolvers, which run before sign-in and could otherwise be used to
 * guess codes). Counters live in `rate_limits` (no client access) and are
 * cleaned up by cleanupExpiredLinkCodes.
 */
async function throttle(request, bucket, max, windowMs, who) {
  const key = crypto.createHash("sha256")
      .update(`${bucket}:${who || clientIp(request)}`).digest("hex").slice(0, 24);
  const ref = db.collection(RATE_LIMITS).doc(key);
  const now = Date.now();
  const blocked = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const d = snap.exists ? snap.data() || {} : {};
    const start = typeof d.windowStart === "number" ? d.windowStart : 0;
    const inWindow = now - start < windowMs;
    const count = inWindow ? Number(d.count) || 0 : 0;
    if (count >= max) return true;
    tx.set(ref, {
      bucket,
      count: count + 1,
      windowStart: inWindow ? start : now,
      updatedAt: FieldValue.serverTimestamp(),
    });
    return false;
  });
  if (blocked) {
    throw new HttpsError(
        "resource-exhausted", "Too many attempts. Try again in a few minutes.",
    );
  }
}

/** Seconds allowed for a package, or null when it has no time limit. */
function timeLimitSeconds(exercise) {
  const minutes = Number(exercise.timeLimitMinutes);
  return Number.isFinite(minutes) && minutes > 0 ? Math.round(minutes * 60) : null;
}

/** Seconds left on an attempt's server clock, or null without a limit. */
function remainingSecondsOf(attempt, limitSeconds) {
  if (!limitSeconds) return null;
  const started = attempt.startedAt && typeof attempt.startedAt.toMillis === "function" ?
    attempt.startedAt.toMillis() : Date.now();
  return Math.max(0, limitSeconds - Math.round((Date.now() - started) / 1000));
}

/** Submitted more than three minutes after the clock ran out. */
const LATE_GRACE_SECONDS = 180;
function isLate(attempt, limitSeconds) {
  if (!limitSeconds) return false;
  const started = attempt.startedAt && typeof attempt.startedAt.toMillis === "function" ?
    attempt.startedAt.toMillis() : Date.now();
  return Date.now() > started + (limitSeconds + LATE_GRACE_SECONDS) * 1000;
}

/** The role of an admin's preview account starts with this (owner 2026-12-22). */
const PREVIEW_ROLE = "preview_";
const isPreviewRole = (role) => String(role || "").startsWith(PREVIEW_ROLE);

/** A student (approved), teacher or parent whose app may be previewed: role, or "". */
function previewableRole(person) {
  if (!person || person.active === false) return "";
  const role = person.role || "student";
  if (role === "teacher" || role === "parent") return role;
  return role === "student" && isApprovedStatus(person.status) ? role : "";
}

/**
 * The caller of a function that opted in to a preview. Closed unless the
 * preview runs now, its admin is still an active admin, and the person it
 * stands for may still be previewed. `uid` / `profile` are that person's
 * (the sample's own when it stands for nobody); `actorUid` is the preview
 * account's, for the little it may write.
 */
async function previewCaller(uid, account, allowed) {
  const role = String(account.role).slice(PREVIEW_ROLE.length);
  const refuse = () => {
    throw new HttpsError("permission-denied", "This is only a preview.", {reason: "preview"});
  };
  if (!allowed.includes(role) || !(millisOf(account.previewUntil) > Date.now())) refuse();
  const owner = account.previewOwner ?
    (await db.collection(USERS).doc(account.previewOwner).get()).data() : null;
  if (!owner || owner.role !== "admin" || owner.active === false) refuse();
  const personUid = String(account.previewOf || "");
  if (!personUid) {
    return {uid, profile: {...account, role}, preview: true, actorUid: uid, sample: true};
  }
  const person = (await db.collection(USERS).doc(personUid).get()).data();
  if (previewableRole(person) !== role) refuse();
  return {uid: personUid, profile: {...person, role}, preview: true, actorUid: uid, sample: false};
}

/**
 * Loads the signed-in caller's profile or throws. An admin's preview account
 * is refused unless the function lists its role in `opts.preview`
 * (`["student"]`, `["student", "teacher", "parent"]`); such a function must then write
 * nothing for `preview` callers but what the contract allows.
 */
async function requireCaller(request, opts = {}) {
  const auth = request.auth;
  if (!auth) throw new HttpsError("unauthenticated", "Sign in first.");
  const snap = await db.collection(USERS).doc(auth.uid).get();
  const profile = snap.exists ? snap.data() || {} : null;
  if (!profile || profile.active === false) {
    throw new HttpsError("permission-denied", "This account is not active.");
  }
  if (isPreviewRole(profile.role)) return previewCaller(auth.uid, profile, opts.preview || []);
  // Build 3: a self-registered student waits for the admin's approval.
  if ((profile.role || "student") === "student" && !isApprovedStatus(profile.status)) {
    throw new HttpsError("permission-denied", "This account is waiting for approval.",
        {reason: "not-approved"});
  }
  return {uid: auth.uid, profile, preview: false, actorUid: auth.uid, sample: false};
}

/** Students made before Build 3 have no `status`: they count as approved. */
function isApprovedStatus(status) {
  return status === undefined || status === null || status === "" || status === "active";
}

/**
 * The published package exercise the student is assigned to, or throws. The
 * sample preview student has no homework of its own (`sample`): published is
 * enough.
 */
async function loadAssignedPackage(exerciseId, studentId, {sample = false} = {}) {
  if (!exerciseId) {
    throw new HttpsError("invalid-argument", "exerciseId is required.");
  }
  const exSnap = await db.collection(EXERCISES).doc(exerciseId).get();
  if (!exSnap.exists) throw new HttpsError("not-found", "Exercise not found.");
  const exercise = exSnap.data() || {};
  if (exercise.isPublished === false) {
    throw new HttpsError("failed-precondition", "This exercise is not published.");
  }
  if (sample) return exercise;
  const assignment = await db.collection(EXERCISE_ASSIGNMENTS)
      .doc(`${exerciseId}_${studentId}`).get();
  if (!assignment.exists) {
    throw new HttpsError(
        "permission-denied", "This exercise is not assigned to you.",
    );
  }
  return exercise;
}

/** Bank items of a package, ordered as the package lists them. */
async function loadPackageItems(exercise) {
  const sheets = Array.isArray(exercise.bankSheets) ?
    exercise.bankSheets.map(String) : [];
  const ids = Array.isArray(exercise.bankQuestionIds) ?
    exercise.bankQuestionIds.map(String) : [];
  const byId = new Map();
  const add = (doc) => {
    if (!doc.exists) return;
    const data = doc.data() || {};
    const created = data.createdAt && typeof data.createdAt.toMillis === "function" ?
      data.createdAt.toMillis() : 0;
    byId.set(doc.id, {id: doc.id, ...data, createdAtMillis: created});
  };
  const bank = db.collection(QUESTION_BANK);
  for (let i = 0; i < sheets.length; i += 30) {
    const chunk = sheets.slice(i, i + 30);
    const [byCode, byTag] = await Promise.all([
      bank.where("sheetCode", "in", chunk).get(),
      // Questions imported before `sheetCode` existed carry the code as a tag.
      bank.where("tags", "array-contains-any", chunk).get(),
    ]);
    byCode.docs.forEach(add);
    byTag.docs.forEach(add);
  }
  if (ids.length) {
    const snaps = await db.getAll(...ids.map((id) => bank.doc(id)));
    snaps.forEach(add);
  }
  return play.orderPackageItems([...byId.values()], sheets, ids);
}

/** Deletes every document [query] finds, at most 300 at a time. */
async function deleteAllOf(query) {
  for (;;) {
    const page = await query.limit(300).get();
    if (page.empty) return;
    const gone = db.batch();
    page.docs.forEach((d) => gone.delete(d.ref));
    await gone.commit();
  }
}

/** How long an account deletion waits for Storage (a callable has 60 s). */
const PHOTO_DELETE_MS = 20 * 1000;

/**
 * Deletes the files in `profile_photos/{uid}/`. Never throws: the sign-in is
 * already gone, so a Storage failure is logged and the deletion goes on.
 * @param {string} uid
 * @return {Promise<boolean>} false when files may be left
 */
async function deleteProfilePhotos(uid) {
  let timer;
  try {
    await Promise.race([
      // `force`: one file that fails does not keep the others.
      getStorage().bucket().deleteFiles({prefix: `profile_photos/${uid}/`, force: true}),
      new Promise((_, reject) => {
        timer = setTimeout(() => reject(new Error("no answer from Storage")), PHOTO_DELETE_MS);
      }),
    ]);
    return true;
  } catch (err) {
    // With `force` the errors come as a list, one per file.
    const messages = [err].flat().map((e) => String((e && e.message) || e));
    logger.error("account deletion: profile photo files left", {uid, messages: messages.slice(0, 5)});
    return false;
  } finally {
    clearTimeout(timer);
  }
}

/**
 * Takes [uid] out of the classes that have not started: the booking goes, the
 * seat is free again (the waiting list gets it) and the voucher's booked count
 * goes down. A class that has started or is closed keeps its record. A student
 * whom staff put on a coming class (no booking, so no seat and no voucher
 * count) goes off it too, or its close would charge the voucher.
 */
async function dropComingBookings(uid, nowMs = Date.now()) {
  const snap = await db.collection("attendance").where("studentId", "==", uid).get();
  const onClass = (a) => a.closed !== true && a.sessionCredited !== true &&
    a.status !== "cancelled" && (a.booked === true || a.attended === true);
  let dropped = 0;
  for (const d of snap.docs) {
    // Years of past classes need no transaction each: moveSession keeps the
    // day here in step with the class.
    const seen = d.data() || {};
    if (!onClass(seen) ||
      (seen.sessionDate && !(sched.startMs(seen.sessionDate, 1439) > nowMs))) continue;
    dropped += await db.runTransaction(async (tx) => {
      const a = (await tx.get(d.ref)).data() || {};
      if (!onClass(a)) return 0;
      const sessionRef = db.collection(CLASS_SESSIONS).doc(String(a.sessionId || "none"));
      const session = await tx.get(sessionRef);
      const s = session.exists ? session.data() || {} : {};
      const day = s.sessionDate || a.sessionDate;
      const start = s.startMinutes ?? a.startMinutes ?? 0;
      if (s.isConcluded === true || !(sched.startMs(day, start) > nowMs)) return 0;
      const termRef = a.classTermId ? db.collection(CLASS_TERMS).doc(a.classTermId) : null;
      const term = termRef ? await tx.get(termRef) : null;
      tx.delete(d.ref);
      if (a.booked !== true) return 1;
      if (session.exists && (Number(s.bookedCount) || 0) > 0) {
        tx.update(sessionRef, {bookedCount: FieldValue.increment(-1)});
      }
      if (term && term.exists && (Number((term.data() || {}).sessionsBooked) || 0) > 0) {
        tx.update(termRef, {sessionsBooked: FieldValue.increment(-1)});
      }
      return 1;
    });
  }
  return dropped;
}

/**
 * The attendance of a deleted account stays (the centre's record), but
 * classmates no longer see the name: the stamp takes it off `class_rosters`
 * (onAttendanceRoster).
 */
async function hideFromRosters(uid) {
  const snap = await db.collection("attendance").where("studentId", "==", uid).get();
  const docs = snap.docs.filter((d) => (d.data() || {}).accountDeleted !== true);
  for (let i = 0; i < docs.length; i += 300) {
    const batch = db.batch();
    docs.slice(i, i + 300).forEach((d) => batch.update(d.ref, {accountDeleted: true}));
    await batch.commit();
  }
}

/** Takes [uid] off every test board they are on. */
async function leaveBoards(uid) {
  const snap = await db.collection(TEST_RESULTS).where("studentId", "==", uid).get();
  const codes = [...new Set(snap.docs.map((d) => (d.data() || {}).codeId).filter(Boolean))];
  await Promise.all(codes.map((c) =>
    db.collection(LEADERBOARDS).doc(c).collection("entries").doc(uid).delete()));
}

/** A claimed placement result stays, its phone number goes. */
async function forgetPlacementContact(uid) {
  const snap = await db.collection(PLACEMENT_RESULTS).where("claimedBy", "==", uid).get();
  for (const d of snap.docs) {
    const attempt = db.collection(TEST_ATTEMPTS).doc(d.id);
    const has = (await attempt.get()).exists;
    const batch = db.batch();
    batch.update(d.ref, {whatsapp: ""});
    batch.delete(db.collection(PLACEMENT_CONTACTS).doc(d.id));
    if (has) batch.update(attempt, {visitorWhatsapp: FieldValue.delete()});
    await batch.commit();
  }
}

/**
 * Deletes what the app keeps about a person beside their profile (review
 * 2026-12-26). The centre's records stay, as the privacy policy says:
 * invoices, vouchers, attendance, results, and the marking items of a
 * supervised test (the teacher still marks it and its review reads the
 * marks). Safe to run again.
 * @return {Promise<boolean>} false when photo files may be left
 */
async function deleteTracesOf(uid) {
  const mine = (col) => db.collection(col).where("studentId", "==", uid);
  // Off the waiting lists first, so a seat that opens is never offered here.
  await deleteAllOf(mine(WAITLIST));
  await dropComingBookings(uid);
  const [photosGone] = await Promise.all([
    deleteProfilePhotos(uid),
    // Owner 2026-12-22: the answers of every exercise go with the account,
    // also the ones in the marking queue (`source` is "package" or "test").
    deleteAllOf(mine(EXERCISE_ANSWERS)),
    deleteAllOf(mine(MARKING_ITEMS).where("source", "==", "package")),
    deleteAllOf(mine(EXERCISE_ATTEMPTS)),
    // Lesson progress is one doc per lesson with its own id.
    deleteAllOf(mine(STUDENT_PROGRESS)),
    deleteAllOf(mine(EXERCISE_ASSIGNMENTS)),
    deleteAllOf(mine(PROGRESS_NOTES)),
    deleteAllOf(mine(LEVEL_PROMOTIONS)),
    deleteAllOf(db.collection(USERS).doc(uid).collection("level_history")),
    deleteAllOf(db.collection(NOTIFICATIONS).where("userId", "==", uid)),
    deleteAllOf(db.collection(PUSH_TOKENS).where("uid", "==", uid)),
    leaveBoards(uid),
    hideFromRosters(uid),
    forgetPlacementContact(uid),
  ]);
  const batch = db.batch();
  for (const col of [EXERCISE_MISTAKES, MISTAKE_SESSIONS, QUIZ_PROGRESS, "quiz_attempts",
    PROMOTION_PROGRESS, PROGRESS_SUMMARY]) {
    batch.delete(db.collection(col).doc(uid));
  }
  await batch.commit();
  return photosGone;
}

/**
 * Deletes the sign-in, everything of `deleteTracesOf`, then the profile. The
 * profile goes last: if a step fails, the person is still on the Users page
 * and the admin deletes them again. Safe to run again.
 */
async function deleteAccountCore(targetUid, actorId, action) {
  const targetSnap = await db.collection(USERS).doc(targetUid).get();
  const target = targetSnap.exists ? targetSnap.data() || {} : {};

  try {
    await getAuth().deleteUser(targetUid);
  } catch (err) {
    if (err && err.code !== "auth/user-not-found") throw err;
  }

  const photosGone = await deleteTracesOf(targetUid);

  const batch = db.batch();
  batch.delete(db.collection(USERS).doc(targetUid));
  // The triggers of the deletions above may have written it again meanwhile;
  // from here on they see no profile and delete it (refreshProgressSummary).
  batch.delete(db.collection(PROGRESS_SUMMARY).doc(targetUid));
  // A preview account leaves nothing, not even its number.
  if (photosGone && action !== "preview.remove") {
    batch.set(db.collection(DELETED_ACCOUNTS).doc(targetUid), {at: FieldValue.serverTimestamp()});
  }
  if (target.role === "teacher") {
    const codes = await db.collection(LINK_CODES)
        .where("teacherId", "==", targetUid).limit(50).get();
    codes.docs.forEach((d) => batch.delete(d.ref));
  }
  // A parent's children forget the link; a child leaves the parent's list.
  if (target.role === "parent") {
    const kids = await db.collection(USERS)
        .where("linkedParentUid", "==", targetUid).limit(50).get();
    kids.docs.forEach((d) => batch.update(d.ref, {
      linkedParentUid: FieldValue.delete(), linkedParentName: FieldValue.delete(),
    }));
  }
  if ((target.role || "student") === "student") {
    const parents = await db.collection(USERS)
        .where("studentIds", "array-contains", targetUid).limit(10).get();
    parents.docs.forEach((d) => batch.update(d.ref, {
      studentIds: FieldValue.arrayRemove(targetUid),
    }));
  }
  batch.set(db.collection(AUDIT_LOGS).doc(), {
    action,
    actorId,
    targetId: targetUid,
    targetEmail: target.email || null,
    targetRole: target.role || null,
    ...(photosGone ? {} : {detail: `Photo files may be left in Storage: profile_photos/${targetUid}/`}),
    createdAt: FieldValue.serverTimestamp(),
  });
  await batch.commit();
}

/**
 * Accounts deleted before 2026-12-26 left their traces: everyone named by a
 * summary, a kept record or the audit log of deletions who has no profile any
 * more is cleaned once (rebuildProgressSummaries). The summary alone is not
 * enough: the first late trigger removes it (refreshProgressSummary).
 * @return {Promise<number>} how many people were cleaned
 */
async function cleanDeletedStudents() {
  const [summaries, deletions, done, ...records] = await Promise.all([
    db.collection(PROGRESS_SUMMARY).select().get(),
    db.collection(AUDIT_LOGS).where("action", "in", ["user.delete", "user.delete.self"]).get(),
    db.collection(DELETED_ACCOUNTS).select().get(),
    ...["attendance", CLASS_TERMS, TEST_RESULTS, EXERCISE_RESULTS]
        .map((col) => db.collection(col).select("studentId").get()),
  ]);
  const cleanedBefore = new Set(done.docs.map((d) => d.id));
  const ids = [...new Set([
    ...summaries.docs.map((d) => d.id),
    ...deletions.docs.map((d) => (d.data() || {}).targetId),
    ...records.flatMap((r) => r.docs.map((d) => (d.data() || {}).studentId)),
  ])].filter((id) => typeof id === "string" && id && !id.includes("/") && !cleanedBefore.has(id));
  let cleaned = 0;
  for (let i = 0; i < ids.length; i += 100) {
    const users = await db.getAll(...ids.slice(i, i + 100).map((id) => db.collection(USERS).doc(id)));
    for (const u of users) {
      if (u.exists) continue;
      try {
        // Photo files that would not go: the next rebuild tries again.
        if (await deleteTracesOf(u.id)) {
          await db.collection(DELETED_ACCOUNTS).doc(u.id).set({at: FieldValue.serverTimestamp()});
        }
        cleaned += 1;
      } catch (err) {
        logger.error(`cleanDeletedStudents: ${u.id}`, err);
      }
    }
  }
  return cleaned;
}

// Nightly backups: Firestore's own scheduled backups (daily, 7-day retention,
// created by the owner on 2026-11-13 with
// `firebase firestore:backups:schedules:create`). The former
// `scheduledFirestoreExport` function was removed the same day.

// ---------------------------------------------------------------------------
// Supervised tests (PLAN.md §3, Build 1). Admins write `test_formats` and
// `test_codes` from the app; everything below is written only here.
// A teacher opens a session for a code and shows its token; a student types
// the token and sits the test part by part, each part on its own server
// clock. Answer keys never leave the server. Pure logic: supervised_test.js.
// ---------------------------------------------------------------------------
const tests = require("./supervised_test");
const marking = require("./marking");

const TEST_CODES = "test_codes";
const TEST_SESSIONS = "test_sessions";
const TEST_ATTEMPTS = "test_attempts";
const TEST_RESULTS = "test_results";
// Build 2A: answers waiting for a teacher (functions write, staff read).
const MARKING_ITEMS = "marking_items";

/**
 * Removes one preview account with its Quiz documents, the only records it
 * can own (owner 2026-12-22). The caller has checked that it is one.
 */
async function deletePreviewAccount(id, actorId) {
  await deleteAccountCore(id, actorId, "preview.remove");
  await Promise.all(["quiz_progress", "quiz_attempts"]
      .map((col) => db.collection(col).doc(id).delete()));
}

/**
 * Closes the running previews of an admin who is switched off, is no longer an
 * admin or is deleted (2026-12-27). firestore.rules looks at the admin itself;
 * storage.rules may open too few documents for that and goes by `previewUntil`.
 */
async function closePreviewsOf(adminUid) {
  const snap = await db.collection(USERS).where("previewOwner", "==", adminUid).get();
  const open = snap.docs.filter((d) => isPreviewRole((d.data() || {}).role) &&
    millisOf((d.data() || {}).previewUntil) > Date.now());
  for (const d of open) await d.ref.update({previewOf: "", previewUntil: Timestamp.now()});
  return open.length;
}

/** Signed-in, active teacher or admin (never a preview). */
async function requireStaff(request) {
  const caller = await requireCaller(request);
  const role = caller.profile.role;
  if (role !== "teacher" && role !== "admin") {
    throw new HttpsError("permission-denied", "Only teachers and admins can do this.");
  }
  return caller;
}

/** Signed-in, active student; `opts` as in requireCaller. */
async function requireStudent(request, opts = {}) {
  const caller = await requireCaller(request, opts);
  if ((caller.profile.role || "student") !== "student") {
    throw new HttpsError("permission-denied", "Only students sit tests.");
  }
  return caller;
}

/** Latin name: nameIndonesian, falling back to name (PLAN.md §3 Names). */
function latinName(profile) {
  const v = String(profile.nameIndonesian || "").trim();
  return v || String(profile.name || "").trim();
}

function millisOf(ts) {
  return ts && typeof ts.toMillis === "function" ? ts.toMillis() : 0;
}

async function loadTestCode(codeId) {
  const id = tests.normalizeTestCode(codeId);
  if (!id) throw new HttpsError("invalid-argument", "codeId is required.");
  const snap = await db.collection(TEST_CODES).doc(id).get();
  if (!snap.exists) throw new HttpsError("not-found", "Test code not found.");
  const code = snap.data() || {};
  return {id, code, format: tests.cleanFormat(code.format)};
}

/** Worksheet items of a code, split into its parts. */
async function loadTestParts(code, format) {
  const items = await loadPackageItems({bankSheets: [String(code.sheetKey || "")]});
  return tests.splitIntoParts(items, format.parts);
}

/** What the start screen shows (no questions). */
function testFacts(codeId, code, format, partClocks, placement = false) {
  return {
    placement: placement === true || code.placement === true,
    codeId,
    code: code.code || codeId,
    family: code.family || "",
    level: code.level || "",
    levelKey: code.levelKey || "",
    releaseYear: code.releaseYear || null,
    parts: format.parts.map((p) => ({
      skill: p.skill, minutes: p.minutes, questions: p.questions, maxScore: p.maxScore,
    })),
    passMark: format.passMark,
    partClocks: partClocks !== false,
  };
}

/** The listening recording of a set of items (one per worksheet). */
function recordingOf(items) {
  const it = items.find((x) => x.sectionAudioUrl && partSkillIsListening(x));
  return it ? String(it.sectionAudioUrl) : "";
}
function partSkillIsListening(item) {
  return tests.partSkillOf(item) === "listening";
}

/**
 * The open part as the player needs it: its questions without keys, the
 * seconds left on its clock and, for listening, how far the recording is.
 * With one clock for the whole paper (`partClocks` false) the only "part"
 * is the whole paper: every question, in part order.
 */
function partPayload(split, format, attempt, nowMs) {
  const partClocks = attempt.partClocks !== false;
  const clock = tests.clockFormat(format, partClocks);
  const index = attempt.partIndex;
  const items = partClocks ? split[index] || [] : split.flat();
  const startedMs = millisOf((attempt.partStartedAt || [])[index]);
  const seconds = tests.partSeconds(clock, index);
  const part = partClocks ? format.parts[index] : null;
  const recording = !partClocks || (part && part.skill === "listening") ?
    recordingOf(items) : "";
  return {
    partIndex: index,
    partCount: clock.parts.length,
    skill: part ? part.skill : "reading",
    questions: play.shareContext(items.map(play.stripQuestion)),
    secondsLeft: tests.secondsLeft(startedMs, seconds, nowMs),
    partSeconds: seconds,
    elapsedSeconds: tests.elapsedSeconds(startedMs, nowMs),
    recordingUrl: recording,
  };
}

/** Wrong tokens per student (not per address: a class shares one Wi-Fi). */
const WRONG_TOKEN_MAX = 8;
const WRONG_TOKEN_WINDOW_MS = 10 * 60 * 1000;
function wrongTokenRef(uid) {
  const key = crypto.createHash("sha256").update(`test-token:${uid}`)
      .digest("hex").slice(0, 24);
  return db.collection(RATE_LIMITS).doc(key);
}
/**
 * Follow-up 2026-11-23: a visitor has no uid, so the visitor path checks two
 * keys: this browser tab (8 wrong tokens) and the address (40, so one
 * classroom Wi-Fi does not block the whole room after a few typos).
 */
const WRONG_TOKEN_MAX_PER_ADDRESS = 40;
async function assertNotTokenBlocked(uid, max = WRONG_TOKEN_MAX) {
  const snap = await wrongTokenRef(uid).get();
  const d = snap.exists ? snap.data() || {} : {};
  const inWindow = Date.now() - (Number(d.windowStart) || 0) < WRONG_TOKEN_WINDOW_MS;
  if (inWindow && (Number(d.count) || 0) >= max) {
    throw new HttpsError(
        "resource-exhausted", "Too many wrong tokens. Try again in a few minutes.",
        {reason: "token-blocked"},
    );
  }
}
async function recordWrongToken(uid) {
  const ref = wrongTokenRef(uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const d = snap.exists ? snap.data() || {} : {};
    const now = Date.now();
    const start = Number(d.windowStart) || 0;
    const inWindow = now - start < WRONG_TOKEN_WINDOW_MS;
    tx.set(ref, {
      bucket: "test-token",
      count: (inWindow ? Number(d.count) || 0 : 0) + 1,
      windowStart: inWindow ? start : now,
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

/** The open session a token belongs to, or null. */
/**
 * Build 9D: sitting 1 lives at `{codeId}_{uid}` (attempt and result), a
 * later sitting n at `{codeId}_{uid}_s{n}`. The sitting-1 attempt keeps
 * `latestSitting`, so every call finds the student's current sitting.
 */
function sittingId(codeId, uid, n) {
  return n > 1 ? `${codeId}_${uid}_s${n}` : `${codeId}_${uid}`;
}

async function currentSitting(codeId, uid, tx = null) {
  const headRef = db.collection(TEST_ATTEMPTS).doc(sittingId(codeId, uid, 1));
  const headSnap = tx ? await tx.get(headRef) : await headRef.get();
  const head = headSnap.exists ? headSnap.data() || {} : null;
  const latest = head ? Math.max(1, Math.floor(Number(head.latestSitting) || 1)) : 1;
  if (latest === 1) {
    return {id: headRef.id, ref: headRef, data: head, headRef, head, latest};
  }
  const ref = db.collection(TEST_ATTEMPTS).doc(sittingId(codeId, uid, latest));
  const snap = tx ? await tx.get(ref) : await ref.get();
  return {id: ref.id, ref, data: snap.exists ? snap.data() || {} : null, headRef, head, latest};
}

async function sessionForToken(token) {
  const snap = await db.collection(TEST_SESSIONS)
      .where("token", "==", token).where("status", "==", "open").limit(1).get();
  if (snap.empty) return null;
  return {id: snap.docs[0].id, session: snap.docs[0].data() || {}};
}

/**
 * Parts whose clock (plus grace) ran out without a submit count as empty
 * and the next part opens now (a reload after a power cut). Returns the new
 * part index and start times; `finished` when no part is left.
 */
function advanceExpiredParts(attempt, testFormat, nowMs) {
  const format = tests.clockFormat(testFormat, attempt.partClocks !== false);
  const startedAt = [...(attempt.partStartedAt || [])];
  let index = attempt.partIndex;
  let changed = false;
  while (index < format.parts.length) {
    const startedMs = millisOf(startedAt[index]);
    if (!tests.isPartLate(startedMs, tests.partSeconds(format, index),
        LATE_GRACE_SECONDS, nowMs)) {
      break;
    }
    index += 1;
    changed = true;
    if (index < format.parts.length) startedAt[index] = Timestamp.fromMillis(nowMs);
  }
  return {changed, partIndex: index, partStartedAt: startedAt,
    finished: index >= format.parts.length};
}

function partEndsAt(format, index, startedTs, partClocks) {
  const clock = tests.clockFormat(format, partClocks !== false);
  return Timestamp.fromMillis(millisOf(startedTs) + tests.partSeconds(clock, index) * 1000);
}

/**
 * Scores an attempt and writes its result (in the caller's transaction).
 * Parts never submitted count as empty.
 */
function writeTestResult(writer, {attemptId, attempt, codeId, code, format, split,
  session}) {
  const scored = tests.scoreTest(split, format, attempt.answers || {}, true);
  const nowMs = Date.now();
  // Build 2A: answers a teacher must look at (half credit, free writing)
  // go to the marking queue; the result stays pending until they are done.
  const teacherId = (session && session.openedBy) || attempt.openedBy || "";
  const context = {
    source: "test",
    resultId: attemptId,
    codeId,
    title: code.code || codeId,
    studentId: attempt.studentId,
    studentName: attempt.studentName || "",
    studentNameChinese: attempt.studentNameChinese || "",
    // The session's teacher, kept for the record. Owner 2026-12-15 (no fixed
    // teacher per student): every teacher reads and marks the queue.
    teacherIds: marking.teacherIdsFor(teacherId),
    createdAt: FieldValue.serverTimestamp(),
  };
  split.forEach((items, i) => {
    const partOf = Object.fromEntries(items.map((it) => [it.id, i]));
    const queue = marking.queueItems(items, (attempt.answers || {})[String(i)] || {},
        scored.parts[i].points, context, partOf);
    for (const q of queue) {
      writer.set(db.collection(MARKING_ITEMS).doc(`${attemptId}_${q.questionId}`), q.data);
    }
  });
  writer.set(db.collection(TEST_RESULTS).doc(attemptId), {
    codeId,
    code: code.code || codeId,
    family: code.family || "",
    level: code.level || "",
    levelKey: code.levelKey || "",
    releaseYear: code.releaseYear || null,
    studentId: attempt.studentId,
    studentName: attempt.studentName || "",
    studentNameChinese: attempt.studentNameChinese || "",
    sessionId: attempt.sessionId || "",
    openedBy: (session && session.openedBy) || attempt.openedBy || "",
    supervisorName: (session && session.openedByName) || attempt.supervisorName || "",
    parts: scored.parts.map(({points, ...p}) => p),
    points: tests.pointsByQuestion(scored),
    total: scored.total,
    max: scored.max,
    passMark: scored.passMark,
    passed: scored.passed,
    valid: true,
    invalidReason: "",
    status: scored.status,
    openMarking: scored.open,
    resultNumber: tests.resultNumber(attemptId, nowMs),
    leftCount: Number(attempt.leftCount) || 0,
    // Build 9D: which sitting of this code (1 = the first; see `counts`).
    sittingNo: Math.max(1, Number(attempt.sittingNo) || 1),
    // Build 3: placement results stay off the board and the count.
    placement: attempt.placement === true || code.placement === true ||
      !!(session && session.placement === true),
    // Server time from start to the last submit: Build 2's leaderboard
    // breaks ties by the shorter time.
    durationSeconds: tests.durationSeconds(millisOf(attempt.startedAt), nowMs),
    finishedAt: Timestamp.fromMillis(nowMs),
    createdAt: FieldValue.serverTimestamp(),
  });
  return scored;
}

/** How long "End test for everyone" waits for the players to send their part. */
const SUBMIT_WAIT_MS = 15 * 1000;

/**
 * Ends a session (the button, or the hourly job for a forgotten one).
 * Build 2A: first stops new joins and asks every sitting student's player
 * to send the open part (`submitRequested` on the attempt, which the player
 * listens to), waits [waitMs], then finishes whoever is still sitting;
 * parts never sent count as empty.
 */
async function finishSession(sessionId, {actorId, actorName, waitMs}) {
  const sessionRef = db.collection(TEST_SESSIONS).doc(sessionId);
  const sSnap = await sessionRef.get();
  const session = sSnap.exists ? sSnap.data() || {} : null;
  if (!session) throw new HttpsError("not-found", "Session not found.");
  if (session.status === "closed") return {closed: true, finished: 0};
  const {id: codeId, code, format} = await loadTestCode(session.codeId);
  const split = await loadTestParts(code, format);
  await sessionRef.update({
    status: "closing", closingAt: FieldValue.serverTimestamp(),
    joinUntil: Timestamp.fromMillis(Date.now()),
  });
  const sitting = (await db.collection(TEST_ATTEMPTS)
      .where("sessionId", "==", sessionId).get()).docs
      .filter((d) => !(d.data() || {}).finishedAt);
  if (sitting.length && waitMs > 0) {
    const batch = db.batch();
    for (const d of sitting) {
      batch.update(d.ref, {submitRequested: true,
        submitRequestedAt: FieldValue.serverTimestamp()});
    }
    await batch.commit();
    await new Promise((resolve) => setTimeout(resolve, waitMs));
  }
  await sessionRef.update({
    status: "closed", closedAt: FieldValue.serverTimestamp(), closedBy: actorId,
  });
  const attempts = await db.collection(TEST_ATTEMPTS)
      .where("sessionId", "==", sessionId).get();
  // Everyone sitting at the start is finished now: by their own player
  // during the wait, or by the loop below.
  const sittingIds = new Set(sitting.map((d) => d.id));
  let byServer = 0;
  let finished = sittingIds.size;
  for (const doc of attempts.docs) {
    const did = await db.runTransaction(async (tx) => {
      const snap = await tx.get(doc.ref);
      const attempt = snap.data() || {};
      if (attempt.finishedAt) return false;
      const closed = {...attempt, partIndex: format.parts.length};
      const whatsapp = attempt.visitor === true ? await visitorWhatsapp(tx, doc.id, attempt) : "";
      tx.update(doc.ref, {
        partIndex: format.parts.length, status: "finished", closedBySession: true,
        finishedAt: FieldValue.serverTimestamp(),
      });
      if (attempt.visitor === true) {
        writePlacementResult(tx, {attemptId: doc.id, attempt: closed, whatsapp, codeId, code,
          format, split, session, resultCode: await freshResultCode()});
      } else {
        writeTestResult(tx, {attemptId: doc.id, attempt: closed, codeId, code, format,
          split, session});
      }
      return true;
    });
    if (did) {
      byServer += 1;
      if (!sittingIds.has(doc.id)) finished += 1;
    }
  }
  await writeAudit({action: "test.session.close", actorId, actorName,
    targetType: "test_session", targetId: sessionId,
    detail: `${codeId}: ${finished} attempts finished (${byServer} by the server)`});
  return {closed: true, finished, byServer};
}

// ---------------------------------------------------------------------------
// Build 2B (docs/PLAN.md §4): leaderboard per test code and the promotion
// count. One trigger on `test_results` keeps both right after every change
// (a new final result, marking that makes it final, invalid / valid again,
// an attempt reset); the pure rules live in promotion.js.
// ---------------------------------------------------------------------------
const promo = require("./promotion");
const LEADERBOARDS = "leaderboards";
const LEVEL_PROMOTIONS = "level_promotions";
// What the student's Tests tab shows: "2 of 3 codes passed" at their level.
const PROMOTION_PROGRESS = "promotion_progress";

async function promotionMinCodes() {
  const snap = await db.collection(SETTINGS).doc("promotion").get();
  const v = Number((snap.data() || {}).minCodes);
  return v >= 1 ? Math.floor(v) : promo.DEFAULT_MIN_CODES;
}

/** Writes or removes the board entry of one student on one code. */
async function syncLeaderboardEntry(codeId, uid, result) {
  if (!codeId || !uid) return;
  const codeSnap = await db.collection(TEST_CODES).doc(codeId).get();
  const code = codeSnap.exists ? codeSnap.data() || {} : {};
  // A deleted account is on no board, also when its kept test is marked or
  // the boards are rebuilt.
  const person = result && (await db.collection(USERS).doc(uid).get()).exists;
  const entry = person ? promo.boardEntryOf(result, code) : null;
  const board = db.collection(LEADERBOARDS).doc(codeId);
  const ref = board.collection("entries").doc(uid);
  if (!entry) {
    await ref.delete();
    return;
  }
  const {finishedAtMs, ...rest} = entry;
  await board.set({
    codeId, code: code.code || codeId, level: code.level || "",
    updatedAt: FieldValue.serverTimestamp(),
  }, {merge: true});
  await ref.set({
    ...rest,
    finishedAt: finishedAtMs === null ? null : Timestamp.fromMillis(finishedAtMs),
    updatedAt: FieldValue.serverTimestamp(),
  });
}

/**
 * Recounts the codes a student passed at their current level (after a move
 * down, or back at a level, only those since then); at
 * `settings/promotion.minCodes` writes one waiting recommendation and tells
 * the admins; below it, withdraws a waiting one. A level reached again gets a
 * new recommendation.
 */
async function syncPromotion(uid) {
  if (!uid) return;
  const userSnap = await db.collection(USERS).doc(uid).get();
  if (!userSnap.exists) return;
  const user = userSnap.data() || {};
  if ((user.role || "student") !== "student") return;
  const levelKey = promo.levelKeyOf(user.level);
  if (!levelKey) return;
  const [minCodes, resultsSnap, pathSnap, historySnap] = await Promise.all([
    promotionMinCodes(),
    db.collection(TEST_RESULTS).where("studentId", "==", uid).get(),
    db.collection(LEVEL_PATHS).doc(levelKey).get(),
    userSnap.ref.collection("level_history").get(),
  ]);
  const sinceMs = promo.levelSinceMs(historySnap.docs.map((d) => d.data()), levelKey);
  // Owner 2026-11-24: a level with a checklist uses it instead of the count.
  const pathItems = pathSnap.exists ? (pathSnap.data() || {}).items || [] : [];
  // Build 9D: a repeat sitting never counts toward promotion. The checklist
  // names its codes, so there the first sitting since the level change counts;
  // else a student who is back at a level could never finish it again.
  const allResults = resultsSnap.docs.map((d) => d.data() || {});
  const countingDocs = promo.doneSince(promo.countingOnly(allResults), "finishedAt", sinceMs);
  const pathDocs = promo.countingOnly(promo.doneSince(allResults, "finishedAt", sinceMs));
  const codeIds = [...new Set([...countingDocs, ...pathDocs].map((x) => x.codeId).filter(Boolean))];
  const codes = {};
  await Promise.all(codeIds.map(async (id) => {
    const s = await db.collection(TEST_CODES).doc(id).get();
    codes[id] = s.exists ? s.data() || {} : {};
  }));
  const withCode = (result) => ({result, code: codes[result.codeId] || {}});
  const rows = countingDocs.map(withCode);
  const state = promo.promotionState(rows, levelKey, minCodes);
  let path = null;
  if (pathItems.length) {
    const exSnap = await db.collection(EXERCISE_RESULTS).where("studentId", "==", uid).get();
    path = promo.pathProgress(pathItems, promo.doneSince(exSnap.docs.map((d) => d.data() || {}),
        "submittedAt", sinceMs), pathDocs.map(withCode));
    state.reached = state.next !== null && path.complete;
  }
  const passedCodes = state.codes.map((id) => {
    const r = rows.find((x) => x.result.codeId === id).result;
    return {codeId: id, code: r.code || id, total: Number(r.total) || 0,
      max: Number(r.max) || 0};
  });
  const ref = db.collection(LEVEL_PROMOTIONS).doc(promo.promotionId(uid, levelKey));
  // `decision` tells the student's card what happened to a recommendation
  // at this level: "" (none yet), "waiting" or "declined".
  const decision = await db.runTransaction(async (tx) => {
    const [snap, now] = await Promise.all([tx.get(ref), tx.get(userSnap.ref)]);
    // The level changed meanwhile: that change wrote the progress itself.
    if (promo.levelKeyOf((now.data() || {}).level) !== levelKey) return null;
    const current = snap.exists ? snap.data() || {} : null;
    const status = current ? current.status : "";
    // A refusal stands while the student stays at the level.
    if (status === "declined" && !(sinceMs > millisOf(current.decidedAt))) return "declined";
    if (state.reached) {
      // Anything but a waiting one is decided or from an earlier stay at this
      // level: a new recommendation takes its place.
      const fresh = status !== "waiting";
      const doc = {
        studentId: uid,
        studentName: latinName(user),
        studentNameChinese: String(user.nameChinese || "").trim(),
        fromKey: levelKey, toKey: state.next,
        fromLevel: `HSK ${levelKey}`, toLevel: `HSK ${state.next}`,
        codes: passedCodes, count: state.count, minCodes: state.minCodes,
        ...(path ? {path: true, done: path.done, total: path.total} : {path: false}),
        status: "waiting",
        updatedAt: FieldValue.serverTimestamp(),
      };
      if (!fresh) {
        tx.update(ref, doc);
      } else {
        // The whole document: nothing of an old decision stays on it.
        tx.set(ref, {...doc, createdAt: FieldValue.serverTimestamp()});
        tx.set(db.collection(NOTIFICATIONS).doc(), {
          kind: "promotion",
          title: "Promotion to check",
          body: path ?
            `${latinName(user)} finished the HSK ${levelKey} checklist: ready for HSK ${state.next}.` :
            `${latinName(user)} passed ${state.count} codes at HSK ${levelKey}: ` +
            `ready for HSK ${state.next}.`,
          titleId: "Kenaikan level perlu diperiksa",
          bodyId: path ?
            `${latinName(user)} menyelesaikan daftar HSK ${levelKey}: siap untuk HSK ${state.next}.` :
            `${latinName(user)} lulus ${state.count} kode di HSK ${levelKey}: ` +
            `siap untuk HSK ${state.next}.`,
          forRole: "admin",
          userId: "",
          targetRoute: "/admin/tests/promotion",
          read: false,
          createdAt: FieldValue.serverTimestamp(),
        });
      }
      return "waiting";
    } else if (status === "waiting") {
      tx.update(ref, {
        status: "withdrawn", codes: passedCodes, count: state.count,
        withdrawnAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    return "";
  });
  if (decision === null) return;
  await db.collection(PROMOTION_PROGRESS).doc(uid).set({
    studentId: uid, level: `HSK ${levelKey}`, levelKey,
    group: promo.groupOf(levelKey), next: state.next ? `HSK ${state.next}` : "",
    count: state.count, minCodes: state.minCodes, codes: passedCodes, decision,
    mode: path ? "path" : "codes",
    done: path ? path.done : 0, total: path ? path.total : 0,
    items: path ? path.items : [],
    updatedAt: FieldValue.serverTimestamp(),
  });
}

// Owner 2026-11-24: the level checklists (`level_paths/{levelKey}`, admin
// writes). An exercise result or a changed checklist refreshes the progress.
const LEVEL_PATHS = "level_paths";

/** Stamps `counts` on every sitting of one code; returns the counting one. */
async function markCountingSittings(codeId, uid) {
  if (!codeId || !uid) return null;
  const snap = await db.collection(TEST_RESULTS)
      .where("studentId", "==", uid).where("codeId", "==", codeId).get();
  const rows = snap.docs.map((d) => ({id: d.id, ref: d.ref, data: d.data() || {}}));
  const chosen = promo.countingSittings(rows.map((x) => x.data)).get(codeId) || null;
  const batch = db.batch();
  let writes = 0;
  for (const x of rows) {
    const counts = x.data === chosen;
    if (x.data.counts !== counts) {
      batch.update(x.ref, {counts});
      writes += 1;
    }
  }
  if (writes) await batch.commit();
  const hit = rows.find((x) => x.data === chosen);
  return hit ? {id: hit.id, data: hit.data} : null;
}

// ---------------------------------------------------------------------------
// Build 3 (docs/PLAN.md §4): registration approval and placement tests.
// A self-registered student is `status: 'pending'` until an admin approves
// them (decideRegistration). A placement result recommends a starting level
// (level_promotions/{uid}_placement, decided on the Promotion screen). A
// visitor with no account sits a placement paper behind a teacher's token
// (startPlacement / submitPlacementPart) and gets a result code that the
// register form and the Approval card read (resolvePlacementResult).
// ---------------------------------------------------------------------------
const placement = require("./placement");
const PLACEMENT_RESULTS = "placement_results";
// 2026-12-25 (privacy): a visitor's WhatsApp number by attempt id
// {whatsapp, createdAt}. Admins read; every teacher reads `test_attempts`.
const PLACEMENT_CONTACTS = "placement_contacts";
const HSK_LEVELS = ["HSK 1", "HSK 2", "HSK 3", "HSK 4", "HSK 5", "HSK 6"];

/** A result code no placement result uses yet. */
async function freshResultCode() {
  for (let i = 0; i < 8; i++) {
    const code = placement.makeResultCode((max) => crypto.randomInt(max));
    const taken = await db.collection(PLACEMENT_RESULTS)
        .where("resultCode", "==", code).limit(1).get();
    if (taken.empty) return code;
  }
  throw new HttpsError("unavailable", "Could not make a result code. Try again.");
}

/**
 * A visitor's WhatsApp number, read in the caller's transaction before its
 * first write. An attempt opened before 2026-12-25 holds it itself.
 */
async function visitorWhatsapp(tx, attemptId, attempt) {
  if (attempt.visitorWhatsapp) return attempt.visitorWhatsapp;
  const snap = await tx.get(db.collection(PLACEMENT_CONTACTS).doc(attemptId));
  return (snap.exists && (snap.data() || {}).whatsapp) || "";
}

/**
 * Scores a visitor's attempt and writes `placement_results/{attemptId}` (in
 * the caller's transaction), with the number of [visitorWhatsapp]. Never a
 * review, never a marking queue: the papers are reused. Answers a teacher
 * would mark count as zero.
 */
function writePlacementResult(writer, {attemptId, attempt, whatsapp, codeId, code, format, split,
  session, resultCode}) {
  const scored = tests.scoreTest(split, format, attempt.answers || {}, true);
  const total = scored.total;
  const passed = tests.allProved(scored.parts) && tests.isPassed(total, scored.passMark, true);
  const nowMs = Date.now();
  const recommended = placement.recommendedKey(code.level || code.levelKey, passed);
  const doc = {
    name: attempt.visitorName || "",
    whatsapp: whatsapp || "",
    codeId,
    code: code.code || codeId,
    level: code.level || "",
    levelKey: code.levelKey || placement.levelKeyOf(code.level),
    parts: scored.parts.map(({points, ...p}) => p),
    total,
    max: scored.max,
    passMark: scored.passMark,
    passed,
    recommendedLevel: recommended ? `HSK ${recommended}` : "",
    resultCode,
    sessionId: attempt.sessionId || "",
    openedBy: (session && session.openedBy) || attempt.openedBy || "",
    supervisorName: (session && session.openedByName) || attempt.supervisorName || "",
    durationSeconds: tests.durationSeconds(millisOf(attempt.startedAt), nowMs),
    finishedAt: Timestamp.fromMillis(nowMs),
    claimedBy: "",
    createdAt: FieldValue.serverTimestamp(),
  };
  writer.set(db.collection(PLACEMENT_RESULTS).doc(attemptId), doc);
  return doc;
}

/** What the visitor's result page shows (no keys, no answers). */
function visitorResultView(r) {
  return {
    finished: true,
    level: r.level || "",
    parts: (r.parts || []).map((p) => ({skill: p.skill, mark: p.mark,
      maxScore: p.maxScore})),
    total: r.total,
    max: r.max,
    passMark: r.passMark,
    passed: r.passed === true,
    recommendedLevel: r.recommendedLevel || "",
    resultCode: r.resultCode || "",
  };
}

/** The placement code a visitor may sit, or throws. */
async function loadPlacementCode(codeId) {
  const loaded = await loadTestCode(codeId);
  if (loaded.code.placement !== true || loaded.code.active === false) {
    throw new HttpsError("failed-precondition", "This is not an open placement test.",
        {reason: "not-placement"});
  }
  if (!loaded.format.parts.length) {
    throw new HttpsError("failed-precondition", "This test code has no parts.");
  }
  return loaded;
}

/** Loads a visitor attempt and checks its key, or throws. */
async function visitorAttempt(attemptId, key) {
  const id = String(attemptId || "").trim();
  if (!id || id.includes("/")) {
    throw new HttpsError("invalid-argument", "attemptId is required.");
  }
  const ref = db.collection(TEST_ATTEMPTS).doc(id);
  const snap = await ref.get();
  const a = snap.exists ? snap.data() || {} : null;
  if (!a || a.visitor !== true || !placement.keyMatches(key, a.keyHash)) {
    throw new HttpsError("permission-denied", "This test link is not valid.",
        {reason: "bad-key"});
  }
  return {ref, attempt: a};
}

/** The placement result of a result code, or null. */
async function placementResultByCode(resultCode) {
  const code = placement.normalizeResultCode(resultCode);
  if (!code) return null;
  const snap = await db.collection(PLACEMENT_RESULTS)
      .where("resultCode", "==", code).limit(1).get();
  if (snap.empty) return null;
  return {id: snap.docs[0].id, ref: snap.docs[0].ref, result: snap.docs[0].data() || {}};
}

/** What a result code shows: no name, no number. */
function placementSummary(r) {
  return {
    resultCode: r.resultCode || "",
    code: r.code || "",
    level: r.level || "",
    total: Number(r.total) || 0,
    max: Number(r.max) || 0,
    passed: r.passed === true,
    recommendedLevel: r.recommendedLevel || "",
    claimed: !!r.claimedBy,
  };
}

/**
 * Keeps `level_promotions/{uid}_placement` for a signed-in student's final,
 * valid placement result: passed = paper level + 1, failed = paper level,
 * nothing when that equals the current level. Tells the admins once.
 */
async function syncPlacement(resultId, result) {
  const uid = result.studentId;
  if (!uid || result.placement !== true) return;
  if ((result.status || "final") !== "final" || result.valid === false) return;
  const userSnap = await db.collection(USERS).doc(uid).get();
  if (!userSnap.exists) return;
  const user = userSnap.data() || {};
  if ((user.role || "student") !== "student") return;
  const ref = db.collection(LEVEL_PROMOTIONS).doc(`${uid}_placement`);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const current = snap.exists ? snap.data() || {} : null;
    // A decided recommendation of this result stays decided (the approve
    // changed the level, so recomputing would compare with the new one).
    if (current && current.resultId === resultId && current.status !== "waiting") return;
    const fromLevel = current && current.resultId === resultId ?
      current.fromLevel : user.level;
    const rec = placement.recommendationFor(fromLevel, result.level || result.levelKey,
        result.passed === true);
    if (!rec) {
      if (current && current.status === "waiting") {
        tx.update(ref, {status: "withdrawn", withdrawnAt: FieldValue.serverTimestamp(),
          updatedAt: FieldValue.serverTimestamp()});
      }
      return;
    }
    const fresh = !current || current.status !== "waiting";
    tx.set(ref, {
      kind: "placement",
      studentId: uid,
      studentName: latinName(user),
      studentNameChinese: String(user.nameChinese || "").trim(),
      fromKey: rec.fromKey, toKey: rec.toKey,
      fromLevel: `HSK ${rec.fromKey}`, toLevel: `HSK ${rec.toKey}`,
      resultId,
      codes: [{codeId: result.codeId || "", code: result.code || result.codeId || "",
        total: Number(result.total) || 0, max: Number(result.max) || 0}],
      paperLevel: result.level || "",
      passed: result.passed === true,
      count: 1, minCodes: 1,
      status: "waiting",
      declineReason: FieldValue.delete(),
      ...(fresh ? {createdAt: FieldValue.serverTimestamp()} : {}),
      updatedAt: FieldValue.serverTimestamp(),
    }, {merge: true});
    if (fresh) {
      tx.set(db.collection(NOTIFICATIONS).doc(), {
        kind: "promotion",
        title: "Placement result to check",
        body: `${latinName(user)} sat a placement test (${result.code || result.codeId}): ` +
          `HSK ${rec.fromKey} → HSK ${rec.toKey}.`,
        titleId: "Hasil tes penempatan perlu diperiksa",
        bodyId: `${latinName(user)} mengikuti tes penempatan (${result.code || result.codeId}): ` +
          `HSK ${rec.fromKey} → HSK ${rec.toKey}.`,
        forRole: "admin",
        userId: "",
        targetRoute: "/admin/tests/promotion",
        read: false,
        createdAt: FieldValue.serverTimestamp(),
      });
    }
  });
}

// ---------------------------------------------------------------------------
// Build 4 (docs/PLAN.md §4): the student progress summary. One document per
// student (`progress_summary/{uid}`) feeds the report screen of every role.
// `refreshProgressSummary` reads the student's documents with bounded
// queries and writes what functions/progress.js decides. Triggers on the
// source collections call it; the daily job refreshes every student (some
// warnings move with time) and sends the warning notices, at most once per
// 7 days per student and warning.
// ---------------------------------------------------------------------------
const progress = require("./progress");
const PROGRESS_SUMMARY = "progress_summary";
const PROGRESS_NOTES = "progress_notes";
const QUIZ_PROGRESS = "quiz_progress";

function msOf(v) {
  if (!v) return null;
  if (typeof v.toMillis === "function") return v.toMillis();
  if (v instanceof Date) return v.getTime();
  if (typeof v === "number") return v;
  return null;
}

/** Rank and board size of [uid] on the board of [codeId], or nulls. */
async function rankOn(codeId, uid) {
  const snap = await db.collection(LEADERBOARDS).doc(codeId).collection("entries").get();
  const entries = snap.docs.map((d) => {
    const e = d.data() || {};
    return {studentId: d.id, total: Number(e.total) || 0,
      seconds: e.seconds === null || e.seconds === undefined ? null : Number(e.seconds),
      finishedAtMs: msOf(e.finishedAt)};
  });
  const ranked = promo.rankEntries(entries);
  const mine = ranked.find((e) => e.studentId === uid);
  return {rank: mine ? mine.rank : null, boardSize: mine ? ranked.length : null};
}

/** Rebuilds `progress_summary/{uid}`; returns the summary or null. */
async function refreshProgressSummary(uid) {
  if (!uid) return null;
  const userSnap = await db.collection(USERS).doc(uid).get();
  const ref = db.collection(PROGRESS_SUMMARY).doc(uid);
  // A deleted account has no summary (the lists read `listed` and the name).
  if (!userSnap.exists) {
    await ref.delete();
    return null;
  }
  const user = userSnap.data() || {};
  if ((user.role || "student") !== "student") return null;
  const [prevSnap, promoSnap, exSnap, attSnap, termSnap, testSnap, noteSnap, histSnap,
    assignSnap, lessonSnap, quizSnap, mistakesSnap] =
    await Promise.all([
      ref.get(),
      db.collection(PROMOTION_PROGRESS).doc(uid).get(),
      db.collection(EXERCISE_RESULTS).where("studentId", "==", uid)
          .orderBy("submittedAt", "desc").limit(200).get(),
      db.collection("attendance").where("studentId", "==", uid)
          .orderBy("sessionDate", "desc").limit(60).get(),
      db.collection(CLASS_TERMS).where("studentId", "==", uid).get(),
      db.collection(TEST_RESULTS).where("studentId", "==", uid).get(),
      db.collection(PROGRESS_NOTES).where("studentId", "==", uid)
          .orderBy("createdAt", "desc").limit(1).get(),
      db.collection(USERS).doc(uid).collection("level_history").get(),
      // Build 9 part 2: the roster block (Students list, drill-downs).
      db.collection(EXERCISE_ASSIGNMENTS).where("studentId", "==", uid).get(),
      db.collection(STUDENT_PROGRESS).where("studentId", "==", uid).get(),
      // Owner 2026-12-22: the Quiz and "My mistakes" are practice too.
      db.collection(QUIZ_PROGRESS).doc(uid).get(),
      db.collection(EXERCISE_MISTAKES).doc(uid).get(),
    ]);
  const playedMs = progress.playedMsOf(
      {lastPlayedMs: msOf(quizSnap.get("lastPlayedAt")), updatedMs: msOf(quizSnap.get("updatedAt"))},
      {lastPlayedMs: msOf(mistakesSnap.get("lastPlayedAt"))});
  const previous = prevSnap.exists ? prevSnap.data() || {} : {};
  const tests = testSnap.docs.map((d) => ({resultId: d.id, ...(d.data() || {})}))
      .map((t) => ({...t, finishedAtMs: msOf(t.finishedAt)}));
  // Ranks of the newest 20 codes on a board.
  const rankCodes = [...new Set(tests
      .filter((t) => (t.status || "final") === "final" && t.valid !== false &&
        t.placement !== true)
      .sort((a, b) => (b.finishedAtMs || 0) - (a.finishedAtMs || 0))
      .map((t) => t.codeId).filter(Boolean))].slice(0, 20);
  const ranks = {};
  await Promise.all(rankCodes.map(async (c) => {
    ranks[c] = await rankOn(c, uid);
  }));
  const note = noteSnap.empty ? null : noteSnap.docs[0].data() || {};
  const summary = progress.summarize({
    user: {level: user.level,
      activeSinceMs: msOf(user.approvedAt) || msOf(user.createdAt)},
    promotion: promoSnap.exists ? promoSnap.data() || {} : {},
    exercises: exSnap.docs.map((d) => {
      const e = d.data() || {};
      return {score: e.score, status: e.status, bySkill: e.bySkill,
        submittedAtMs: msOf(e.submittedAt)};
    }),
    playedMs,
    attendance: attSnap.docs.map((d) => {
      const a = d.data() || {};
      return {sessionDate: a.sessionDate, status: a.attendanceStatus,
        title: a.sessionTitle || "", cancelled: a.status === "cancelled",
        teacherId: a.teacherId || "", termId: a.classTermId || "", attended: a.attended === true};
    }),
    terms: termSnap.docs.map((d) => {
      const t = d.data() || {};
      return {...t, id: d.id, createdAtMs: msOf(t.createdAt) || msOf(t.purchasedAt)};
    }),
    tests: tests.map((t) => ({...t, ...(ranks[t.codeId] || {})})),
    note: note ? {text: note.text, teacherName: note.teacherName,
      createdAtMs: msOf(note.createdAt)} : null,
    levelHistory: histSnap.docs.map((d) => {
      const h = d.data() || {};
      return {from: h.from, to: h.to, kind: h.kind, dateMs: msOf(h.date)};
    }),
    previous,
  }, Date.now());
  const rosterIn = await rosterInputs(uid, user, exSnap, attSnap, termSnap, assignSnap,
      lessonSnap);
  const {roster, stamps} = progress.rosterOf({...rosterIn, playedMs}, Date.now());
  const chinese = String(user.nameChinese || "").trim();
  const latin = latinName(user);
  const doc = {
    ...summary,
    roster,
    // Drill-downs list students by the staff label, as the app sorts them.
    nameLower: (chinese && latin ? `${chinese} (${latin})` : chinese || latin).toLowerCase(),
    listed: user.active !== false && isApprovedStatus(user.status),
    studentId: uid,
    studentName: latinName(user),
    studentNameChinese: String(user.nameChinese || "").trim(),
    teacherId: String(user.teacherId || ""),
    active: user.active !== false,
    notifiedAt: previous.notifiedAt || {},
    updatedAt: FieldValue.serverTimestamp(),
  };
  // The account may have been deleted while this was counting.
  const kept = await db.runTransaction(async (tx) => {
    const still = (await tx.get(userSnap.ref)).exists;
    if (still) tx.set(ref, doc);
    else tx.delete(ref);
    return still;
  });
  if (!kept) return null;
  await stampAssignments(stamps);
  return summary;
}

/**
 * Build 9 part 2: what `progress.rosterOf` needs. Results come from the
 * newest 200 already read; an assignment whose exercise is not among them
 * is looked up on its own (a student with a long history).
 */
async function rosterInputs(uid, user, exSnap, attSnap, termSnap, assignSnap, lessonSnap) {
  const exercises = exSnap.docs.map((d) => {
    const e = d.data() || {};
    return {exerciseId: e.exerciseId || "", score: e.score, status: e.status,
      submittedAtMs: msOf(e.submittedAt)};
  });
  const seen = new Set(exercises.map((e) => e.exerciseId));
  const missing = [...new Set(assignSnap.docs.map((d) => String((d.data() || {}).exerciseId || "")))]
      .filter((id) => id && !seen.has(id));
  if (exSnap.size >= 200 && missing.length) {
    const older = await Promise.all(missing.slice(0, 100).map((id) => db.collection(EXERCISE_RESULTS)
        .where("studentId", "==", uid).where("exerciseId", "==", id).get()));
    for (const snap of older) {
      for (const d of snap.docs) {
        const e = d.data() || {};
        exercises.push({exerciseId: e.exerciseId || "", score: e.score, status: e.status,
          submittedAtMs: msOf(e.submittedAt)});
      }
    }
  }
  return {
    assignments: assignSnap.docs.map((d) => {
      const a = d.data() || {};
      return {id: d.id, exerciseId: String(a.exerciseId || ""), assignedAtMs: msOf(a.assignedAt),
        dueAtMs: msOf(a.dueDate), done: a.done, bestScore: a.bestScore};
    }),
    exercises,
    terms: termSnap.docs.map((d) => d.data() || {}),
    lessons: lessonSnap.docs.map((d) => {
      const x = d.data() || {};
      return {lessonId: x.lessonId, completed: x.completed, score: x.score,
        completedAtMs: msOf(x.completedAt)};
    }),
    attendance: attSnap.docs.map((d) => {
      const a = d.data() || {};
      // A class removed from the voucher (cancelled) is not attendance.
      return {attended: a.attended === true && a.status !== "cancelled",
        joinedAtMs: msOf(a.joinedAt)};
    }),
    user: {lessonsPerTerm: user.termSize, level: user.level},
  };
}

/** Writes `done` / `bestScore` on the assignments whose stamp changed. */
async function stampAssignments(stamps) {
  if (!stamps.length) return;
  // 2026-12-01 (PLAN note): update only assignments that still exist. A merge
  // brought back an assignment deleted during the refresh as a two-field
  // ghost; an update of a missing one is skipped instead.
  const writer = db.bulkWriter();
  writer.onWriteError((err) => err.code !== 5 && err.failedAttempts < 3); // 5 = NOT_FOUND
  for (const st of stamps) {
    writer.update(db.collection(EXERCISE_ASSIGNMENTS).doc(st.id),
        {done: st.done, bestScore: st.bestScore}).catch(() => {});
  }
  await writer.close();
}

/** A refresh never fails the write that triggered it. */
async function safeRefresh(uid, why) {
  try {
    await refreshProgressSummary(uid);
  } catch (err) {
    logger.error(`progress summary ${uid} (${why})`, err);
  }
}

function studentIdOfEvent(event) {
  const before = event.data && event.data.before.exists ? event.data.before.data() : null;
  const after = event.data && event.data.after.exists ? event.data.after.data() : null;
  return String(((after || before) || {}).studentId || "");
}

/** Whether [uid] is a teacher who is switched on (someone to notify). */
async function isActiveTeacher(uid) {
  if (!uid) return false;
  return activeTeacher((await db.collection(USERS).doc(uid).get()).data());
}

/** Active, approved students (the daily pass and the rebuild). */
async function activeStudentIds() {
  const snap = await db.collection(USERS).where("role", "==", "student").get();
  return snap.docs.filter((d) => {
    const u = d.data() || {};
    return u.active !== false && isApprovedStatus(u.status);
  }).map((d) => d.id);
}

/**
 * The daily pass: refresh every active student's summary, then send the
 * warning notices that are due (the spec's table: who hears about which
 * warning), at most once per 7 days per student and warning. "Teacher" = the
 * main teachers of the student's last 30 days (progress.recentTeachersOf);
 * the admins hear it when there is none.
 */
async function dailyProgressPass() {
  const nowMs = Date.now();
  const ids = await activeStudentIds();
  const teachesNow = new Map(); // uid -> an active teacher account
  let notices = 0;
  for (const uid of ids) {
    try {
      await refreshProgressSummary(uid);
      const ref = db.collection(PROGRESS_SUMMARY).doc(uid);
      const snap = await ref.get();
      const s = snap.data() || {};
      const due = progress.noticesDue(s, nowMs, s.notifiedAt || {});
      if (!due.length) continue;
      for (const id of s.recentTeacherIds || []) {
        if (!teachesNow.has(id)) teachesNow.set(id, await isActiveTeacher(id));
      }
      const teacherIds = (s.recentTeacherIds || []).filter((id) => teachesNow.get(id));
      const name = AppUserLabel(s);
      const batch = db.batch();
      const notified = {...(s.notifiedAt || {})};
      for (const d of due) {
        const base = {kind: "progress", ...progress.noticeText(d.id, name, d.detail, d.detailId),
          read: false, studentId: uid, warning: d.id, createdAt: FieldValue.serverTimestamp()};
        for (const target of progress.noticeTargets(d.roles, uid, teacherIds)) {
          batch.set(db.collection(NOTIFICATIONS).doc(), {...base, ...target});
          notices += 1;
        }
        notified[String(d.id)] = nowMs;
      }
      batch.update(ref, {notifiedAt: notified});
      await batch.commit();
    } catch (err) {
      logger.error(`dailyProgressPass: ${uid}`, err);
    }
  }
  logger.info(`dailyProgressPass: ${ids.length} summaries, ${notices} notices`);
  return {students: ids.length, notices};
}

/** `中文名 (Latin)` from a summary (staff read the notices). */
function AppUserLabel(s) {
  const c = String(s.studentNameChinese || "").trim();
  const l = String(s.studentName || "").trim();
  if (!c) return l;
  if (!l) return c;
  return `${c} (${l})`;
}

// Build 9A session 2: the Users list's search index on every account
// (`nameLower`, `searchPrefixes`, `listed`; pure logic in user_search.js).
const userSearch = require("./user_search");

// ---------------------------------------------------------------------------
// Build 9 part 2: the question bank and the package list read a page at a
// time from small index fields kept here (functions/list_index.js).
// ---------------------------------------------------------------------------
const listIndex = require("./list_index");
const BANK_SHEETS = "bank_sheets";

/** The questions of one worksheet (code field, or the code as a tag). */
async function sheetItems(key, tx) {
  const read = (q) => (tx ? tx.get(q) : q.get());
  const [byCode, byTag] = await Promise.all([
    read(db.collection(QUESTION_BANK).where("sheetCode", "==", key)),
    read(db.collection(QUESTION_BANK).where("tags", "array-contains", key)),
  ]);
  const byId = new Map();
  for (const d of [...byCode.docs, ...byTag.docs]) {
    const item = {id: d.id, ...(d.data() || {})};
    if (listIndex.sheetKeyOf(item) === key) byId.set(d.id, item);
  }
  return [...byId.values()];
}

function sheetDocData(summary) {
  const {createdAtMs, ...rest} = summary;
  return {...rest, createdAt: createdAtMs === null ? null : Timestamp.fromMillis(createdAtMs),
    updatedAt: FieldValue.serverTimestamp()};
}

/** Rewrites (or removes) the index document of a worksheet / question. */
async function reindexSheet(key, item) {
  const id = listIndex.sheetDocId(key, item && item.id);
  const ref = db.collection(BANK_SHEETS).doc(id);
  // 2026-12-01 (PLAN note): read the sheet's questions and write its summary
  // in one transaction, so questions saved one after another cannot leave an
  // old count (the last write's transaction re-reads and wins).
  return db.runTransaction(async (tx) => {
    const items = key ? await sheetItems(key, tx) : (item ? [item] : []);
    const before = await tx.get(ref);
    const summary = listIndex.sheetSummaryOf(key, items);
    if (!summary) {
      if (before.exists) tx.delete(ref);
      return {id, category: null, changedCategory: before.exists};
    }
    tx.set(ref, sheetDocData(summary));
    const old = before.exists ? (before.data() || {}).category : null;
    return {id, category: summary.category, changedCategory: old !== summary.category};
  });
}

/** The type of exercise of a package: its first worksheet's (or question's). */
async function packageCategory(e) {
  for (const key of e.bankSheets || []) {
    const s = await db.collection(BANK_SHEETS).doc(listIndex.sheetDocId(key)).get();
    if (s.exists) return String((s.data() || {}).category || "exercise");
  }
  for (const qid of e.bankQuestionIds || []) {
    const q = await db.collection(QUESTION_BANK).doc(qid).get();
    if (q.exists) return String((q.data() || {}).category || "exercise");
  }
  return null;
}

async function reindexExercise(ref, data) {
  const e = data || {};
  const fields = listIndex.exerciseListFieldsOf(e, await packageCategory(e), Date.now());
  if (listIndex.sameListFields(e, fields)) return false;
  await ref.update({...fields, listAt: Timestamp.fromMillis(fields.listAt)});
  return true;
}

// ---------------------------------------------------------------------------
// Build 5 (docs/PLAN.md §4, Must 6): vouchers expire after their validity.
// Active terms whose deadline has passed become `expired`; the remaining
// sessions are forfeited, a ledger entry is written, and the student, a
// linked parent and the admins are told. Idempotent: an expired term is
// never active again.
// ---------------------------------------------------------------------------
async function expireVouchersNow(nowMs = Date.now()) {
  const today = payments.jakartaDate(nowMs);
  const snap = await db.collection(CLASS_TERMS).where("status", "==", "active").get();
  const due = payments.expiredTerms(snap.docs.map((d) => ({id: d.id, ...(d.data() || {})})),
      today);
  let expired = 0;
  for (const t of due) {
    const ref = db.collection(CLASS_TERMS).doc(t.id);
    try {
      const done = await db.runTransaction(async (tx) => {
        const cur = await tx.get(ref);
        const term = cur.data() || {};
        if ((term.status || "active") !== "active") return null;
        const forfeited = Math.max(0, Number(term.sessionsRemaining) || 0);
        tx.update(ref, {status: "expired", sessionsForfeited: forfeited,
          expiredAt: FieldValue.serverTimestamp()});
        tx.set(db.collection(VOUCHER_HISTORY).doc(`${t.id}_expiry`), {
          kind: "expiry", studentId: term.studentId || "", termId: t.id,
          sessions: -forfeited, nameChinese: term.nameChinese || "",
          deadlineDate: term.deadlineDate || "", date: FieldValue.serverTimestamp(),
        });
        return {studentId: term.studentId || "", forfeited,
          deadline: term.deadlineDate || "", name: term.nameChinese || ""};
      });
      if (!done) continue;
      expired += 1;
      const userSnap = done.studentId ?
        await db.collection(USERS).doc(done.studentId).get() : null;
      const user = userSnap && userSnap.exists ? userSnap.data() || {} : {};
      const label = latinName(user) || "A student";
      const body = `${done.name ? done.name + " · " : ""}voucher ended on ${done.deadline}` +
        (done.forfeited ? `; ${done.forfeited} unused sessions expired.` : ".");
      const endedId = `${done.name ? ` (${done.name})` : ""} berakhir pada ${done.deadline}` +
        (done.forfeited ? `; ${done.forfeited} sesi yang belum dipakai hangus.` : ".");
      const batch = db.batch();
      const base = {kind: "session", title: "Voucher expired", titleId: "Voucher berakhir",
        read: false, createdAt: FieldValue.serverTimestamp()};
      const about = {...base, body: `${label}: ${body}`,
        bodyId: `${latinName(user) || "Seorang murid"}: voucher${endedId}`};
      if (done.studentId) {
        batch.set(db.collection(NOTIFICATIONS).doc(), {...base, body: `Your ${body}`,
          bodyId: `Voucher Anda${endedId}`,
          forRole: "student", userId: done.studentId, targetRoute: "/student"});
      }
      if (user.linkedParentUid) {
        batch.set(db.collection(NOTIFICATIONS).doc(), {...about,
          forRole: "parent", userId: user.linkedParentUid, targetRoute: "/parent"});
      }
      batch.set(db.collection(NOTIFICATIONS).doc(), {...about,
        forRole: "admin", userId: "", targetRoute: "/admin"});
      await batch.commit();
    } catch (err) {
      logger.error(`expireVouchers: ${t.id}`, err);
    }
  }
  logger.info(`expireVouchers: ${expired} expired`);
  return {expired};
}

/**
 * 2026-12-25 (privacy): attempts made before `placement_contacts` hold the
 * visitor's number where every teacher reads it. Takes it off, at most [max]
 * a run; it moves to the contact when the result does not have it yet. Once
 * all are done the query finds nothing.
 */
async function moveVisitorNumbers(nowMs, max = 500) {
  const snap = await db.collection(TEST_ATTEMPTS).where("visitorWhatsapp", ">", "").limit(max).get();
  let moved = 0;
  for (const d of snap.docs) {
    try {
      await db.runTransaction(async (tx) => {
        const [cur, result] = [await tx.get(d.ref),
          await tx.get(db.collection(PLACEMENT_RESULTS).doc(d.id))];
        const a = cur.data() || {};
        if (!a.visitorWhatsapp) return;
        tx.update(d.ref, {visitorWhatsapp: FieldValue.delete()});
        if (result.exists) return;
        tx.set(db.collection(PLACEMENT_CONTACTS).doc(d.id), {whatsapp: a.visitorWhatsapp,
          createdAt: a.startedAt || Timestamp.fromMillis(nowMs)});
      });
      moved += 1;
    } catch (err) {
      // One that fails is tried again tomorrow and never stops the clean-up.
      logger.error(`moveVisitorNumbers: ${d.id}`, err);
    }
  }
  return moved;
}

/**
 * Follow-up 2026-11-23 (privacy): clears the name and WhatsApp number of
 * visitor placement results nobody claimed after
 * `settings/placement.retentionDays` (default 180), on the result and on
 * its attempt, and deletes every `placement_contacts` document that old.
 * Marks stay for the item analysis.
 */
async function cleanPlacementResultsNow(nowMs = Date.now()) {
  const cfg = await db.collection(SETTINGS).doc("placement").get();
  const days = Number((cfg.data() || {}).retentionDays) >= 1 ?
    Number((cfg.data() || {}).retentionDays) : placement.RETENTION_DAYS;
  const before = Timestamp.fromMillis(nowMs - days * 86400000);
  const moved = await moveVisitorNumbers(nowMs);
  const snap = await db.collection(PLACEMENT_RESULTS).where("finishedAt", "<=", before).get();
  let cleared = 0;
  for (const d of snap.docs) {
    const r = d.data() || {};
    if (!placement.retentionDue({...r, finishedAtMs: millisOf(r.finishedAt)}, nowMs, days)) continue;
    const batch = db.batch();
    batch.update(d.ref, {name: "", whatsapp: "", personalDataClearedAt: FieldValue.serverTimestamp()});
    const att = db.collection(TEST_ATTEMPTS).doc(d.id);
    if ((await att.get()).exists) {
      // The name is on the attempt twice (the supervision screen shows studentName).
      batch.update(att, {visitorName: "", studentName: "", visitorWhatsapp: FieldValue.delete()});
    }
    await batch.commit();
    cleared += 1;
  }
  // Also a claimed result's (it has the number itself) and an attempt's that
  // never got a result.
  const old = await db.collection(PLACEMENT_CONTACTS).where("createdAt", "<=", before).limit(500).get();
  if (old.size) {
    const batch = db.batch();
    old.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();
  }
  logger.info(`cleanPlacementResults: ${cleared} cleared, ${old.size} contacts deleted ` +
    `(${days} days), ${moved} numbers taken off attempts`);
  return {cleared, days, contacts: old.size, moved};
}

// ---------------------------------------------------------------------------
// Build 6 (docs/PLAN.md §4): the weekly timetable and booking. Schedules are
// written only by `saveSchedule` (admin) so the conflict check cannot be
// skipped; sessions are generated two weeks ahead with deterministic ids;
// students book and cancel through functions that reserve a voucher
// session. Pure logic in functions/scheduling.js.
// ---------------------------------------------------------------------------
const sched = require("./scheduling");
const {bookingWentBack, inClass} = require("./rosters");
const SCHEDULES = "schedules";
const SCHEDULE_LOCKS = "schedule_locks";
const DAYS_OFF = "teacher_days_off";
const CLASS_SESSIONS = "class_sessions";

/** The centre's rooms while `settings/rooms` is missing (as in the app). */
const DEFAULT_ROOMS = ["Main", "Sub Room"];

async function schedulingSettings() {
  const [snap, roomsSnap] = await Promise.all(["scheduling", "rooms"]
      .map((id) => db.collection(SETTINGS).doc(id).get()));
  const d = snap.exists ? snap.data() || {} : {};
  const names = roomsSnap.exists ? (roomsSnap.data() || {}).names : null;
  const num = (v, f) => Number.isFinite(Number(v)) && Number(v) >= 0 ? Number(v) : f;
  return {
    rooms: Array.isArray(names) ? names.map((r) => String(r || "").trim()).filter(Boolean) : DEFAULT_ROOMS,
    minGapMinutes: num(d.minGapMinutes, sched.DEFAULTS.minGapMinutes),
    weeklyHoursWarning: num(d.weeklyHoursWarning, sched.DEFAULTS.weeklyHoursWarning),
    defaultCapacity: num(d.defaultCapacity, sched.DEFAULTS.defaultCapacity) || 8,
    // Owner 2026-11-23: a class with fewer booked students closes by itself
    // this many hours before its start (0 students = rule off). Off until
    // the admin saves a number in Timetable rules, so live classes are not
    // cancelled before the centre starts using bookings.
    minStudents: num(d.minStudents, 0),
    minStudentsHours: num(d.minStudentsHours, 3),
    // Owner 2026-11-23: teachers are taken as ready all the time. On, the
    // thesis's availability check, schedule confirmation, late check-in
    // and teacher recap come back.
    teacherReadiness: d.teacherReadiness === true,
    // Owner 2026-12-14: an absence uses no session; on = the thesis rule.
    absentUsesSession: d.absentUsesSession === true,
  };
}

/** A clean schedule from the form. */
function scheduleFromInput(data, settings) {
  const n = (v) => Math.round(Number(v));
  const teacherId = String(data.teacherId || "").trim();
  return {
    id: String(data.id || "").trim() || null,
    className: String(data.className || "").trim().slice(0, 80),
    weekday: n(data.weekday),
    startMinutes: n(data.startMinutes),
    endMinutes: n(data.endMinutes),
    room: sched.roomName(data.room, settings.rooms),
    teacherId,
    // Owner 2026-11-23: helper teachers besides the main one.
    coTeacherIds: sched.cleanCoTeachers(data.coTeacherIds, teacherId),
    capacity: Number.isFinite(Number(data.capacity)) && Number(data.capacity) > 0 ?
      Math.min(n(data.capacity), sched.MAX_CAPACITY) : settings.defaultCapacity,
    level: String(data.level || "").trim().slice(0, 20),
    validFrom: String(data.validFrom || "").trim(),
    validTo: String(data.validTo || "").trim(),
    active: data.active !== false,
  };
}

const docRows = (q) => (q ? q.docs.map((d) => ({id: d.id, ...(d.data() || {})})) : []);
const uniqueById = (list) => [...new Map(list.map((x) => [x.id, x])).values()];

/**
 * One teacher's profile, schedules, days off and future sessions outside the
 * weekly timetable (one-off, moved, as a substitute), as main teacher or as
 * helper (owner 2026-11-23).
 */
async function teacherContext(uid, read) {
  const snap = await read(db.collection(USERS).doc(uid));
  const teacher = snap && snap.exists ? snap.data() || {} : null;
  const [a, b, c, d, off] = await Promise.all([
    read(db.collection(SCHEDULES).where("teacherId", "==", uid)),
    read(db.collection(SCHEDULES).where("coTeacherIds", "array-contains", uid)),
    read(db.collection(CLASS_SESSIONS).where("teacherId", "==", uid)),
    read(db.collection(CLASS_SESSIONS).where("coTeacherIds", "array-contains", uid)),
    read(db.collection(DAYS_OFF).where("teacherId", "==", uid)),
  ]);
  const today = sched.jakartaDate(Date.now());
  return {
    uid,
    teacher,
    name: teacher ? latinName(teacher) : "",
    schedules: uniqueById([...docRows(a), ...docRows(b)]),
    sessions: uniqueById([...docRows(c), ...docRows(d)]).filter((x) => sched.offTimetable(x) &&
      String(x.sessionDate || "") >= today),
    daysOff: docRows(off).map((x) => String(x.date || "")),
  };
}

/** Everything the conflict check needs, read outside or inside a transaction. */
async function scheduleContext(s, settings, read = (q) => q.get()) {
  const ids = sched.teachersOf(s);
  const people = await Promise.all(ids.map((uid) => teacherContext(uid, read)));
  const today = sched.jakartaDate(Date.now());
  // Not by room: an old class may have it in another spelling. Every weekday:
  // the free times that are suggested come from this list too.
  const inRoom = (x) => sched.roomKey(x.room) === sched.roomKey(s.room);
  const [rSched, rSess] = await Promise.all([
    s.room ? read(db.collection(SCHEDULES)) : null,
    s.room ? read(db.collection(CLASS_SESSIONS).where("sessionDate", ">=", today)) : null,
  ]);
  const main = people[0] || {teacher: null, name: "", schedules: [], sessions: [], daysOff: []};
  return {
    teacher: main.teacher,
    helpers: people.slice(1),
    ctx: {
      teacherName: main.name,
      teacherSchedules: main.schedules,
      roomSchedules: docRows(rSched).filter(inRoom),
      teacherSessions: main.sessions,
      teacherDaysOff: main.daysOff,
      roomSessions: docRows(rSess).filter((x) => sched.offTimetable(x) && inRoom(x)),
      availability: settings.teacherReadiness && main.teacher && main.teacher.availability ?
        main.teacher.availability : null,
      gapMinutes: settings.minGapMinutes,
    },
  };
}

const activeTeacher = (t) => !!t && t.role === "teacher" && t.active !== false;

function checkResult(s, teacher, ctx, settings, helpers = []) {
  const reasons = [...sched.validate(s, teacher ?
    {name: latinName(teacher), levels: teacher.levels || []} : null)];
  if (!activeTeacher(teacher)) {
    if (s.teacherId) {
      reasons.push({code: "teacher", text: "Pick an active teacher.", textId: "Pilih guru yang aktif."});
    }
  }
  for (const h of helpers) {
    if (!activeTeacher(h.teacher)) {
      reasons.push({code: "teacher", text: "Every helper teacher must be an active teacher.",
        textId: "Setiap guru pendamping harus guru yang aktif."});
    }
  }
  if (!reasons.length) {
    reasons.push(...sched.conflicts(s, ctx));
    // A helper teacher may not teach elsewhere at that time either.
    for (const h of helpers) {
      reasons.push(...sched.conflicts({...s, teacherId: h.uid}, {
        teacherName: h.name, teacherSchedules: h.schedules, teacherSessions: h.sessions,
        roomSchedules: [], roomSessions: [],
        availability: settings.teacherReadiness && h.teacher && h.teacher.availability ?
          h.teacher.availability : null,
        gapMinutes: ctx.gapMinutes,
      }));
    }
  }
  const warnings = [];
  const mine = ctx.teacherSchedules.filter((x) => x.id !== s.id);
  const hours = sched.weeklyHours([...mine, s]);
  if (hours > settings.weeklyHoursWarning) {
    warnings.push({code: "hours", text: `${ctx.teacherName || "The teacher"} would teach ` +
      `${hours} hours a week (more than ${settings.weeklyHoursWarning}).`,
    textId: `${ctx.teacherName || "Guru ini"} akan mengajar ${hours} jam seminggu ` +
      `(lebih dari ${settings.weeklyHoursWarning}).`});
  }
  // 2026-12-25: a day off does not stop a weekly class; the admin is told.
  if (s.active !== false) {
    const today = sched.jakartaDate(Date.now());
    warnings.push(...sched.daysOffWarnings(s, ctx.teacherName, ctx.teacherDaysOff, today),
        ...helpers.flatMap((h) => sched.daysOffWarnings(s, h.name, h.daysOff, today)));
  }
  const length = Math.max(30, (s.endMinutes - s.startMinutes) || 90);
  // One-off sessions in the period count too (seen 2026-11-23: a free time
  // was offered that a one-off class then blocked).
  const inPeriod = (d) => (!s.validFrom || d >= s.validFrom) && (!s.validTo || d <= s.validTo);
  const helperBusy = helpers.flatMap((h) => [...h.schedules, ...h.sessions]);
  const oneOffs = [...ctx.teacherSessions, ...ctx.roomSessions,
    ...helpers.flatMap((h) => h.sessions)]
      .filter((x) => !(x.scheduleId && x.scheduleId === s.id) && inPeriod(String(x.sessionDate || "")))
      .map((x) => ({...x, weekday: sched.weekdayOf(x.sessionDate)}));
  const busy = [...mine, ...ctx.roomSchedules.filter((x) => x.id !== s.id),
    ...helperBusy.filter((x) => x.id !== s.id && x.weekday), ...oneOffs];
  const hoursOpen = ctx.availability || sched.openAllWeek();
  const suggestions = reasons.length ?
    sched.suggestFreeSlots(hoursOpen, busy, s.weekday, length, settings.minGapMinutes, 5) : [];
  return {ok: reasons.length === 0, reasons, warnings, suggestions};
}

async function requireAdmin(request) {
  const caller = await requireCaller(request);
  if (caller.profile.role !== "admin") {
    throw new HttpsError("permission-denied", "Only admins manage the timetable.");
  }
  return caller;
}

/**
 * 2026-12-25: a coming session of a schedule that no longer meets that day
 * (another weekday or period). Nobody booked and nobody waiting: cancelled
 * without a notice (`schedule_changed`; not in the teacher's recap). Else it
 * stays, flagged for the admin. One that was moved, has started, is closed or
 * cancelled is left alone; a moved one goes only when it is the class of the
 * day [standsFor] and the schedule left that day.
 * @return {Promise<string>} `cancelled`, `flagged` or `same`
 */
async function leaveOldDay(ref, nowMs, standsFor = "") {
  return db.runTransaction(async (tx) => {
    const c = (await tx.get(ref)).data() || {};
    const away = c.moved === true && !(standsFor && c.standsFor === standsFor);
    if (away || c.isConcluded === true ||
        !["scheduled", "needs_teacher"].includes(tday.effectiveStatus(c, nowMs)) ||
        nowMs >= tday.atMs(c.sessionDate, c.startMinutes)) return "same";
    const atts = await tx.get(db.collection("attendance").where("sessionId", "==", ref.id));
    const waits = await tx.get(db.collection(WAITLIST).where("sessionId", "==", ref.id));
    if ((Number(c.bookedCount) || 0) > 0 || !waits.empty ||
        atts.docs.some((d) => inClass(d.data()))) {
      if (c.scheduleChanged === true) return "same";
      tx.update(ref, {scheduleChanged: true, updatedAt: FieldValue.serverTimestamp()});
      return "flagged";
    }
    tx.update(ref, {status: "cancelled", cancelReason: "schedule_changed", isOpen: false,
      ...(c.scheduleChanged === undefined ? {} : {scheduleChanged: FieldValue.delete()}),
      cancelledAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp()});
    return "cancelled";
  });
}

/**
 * Creates the next 14 days of sessions of every active schedule (or of
 * [scheduleIds]); deterministic ids, so a second run creates nothing. A
 * session on the teacher's day off is `needs_teacher`. A future session
 * with no bookings follows its schedule's edits; one with bookings is
 * flagged for the admin (the flag goes when it matches its schedule again).
 * 2026-12-25: a substitute stays on their session, and a session the admin
 * moved keeps its date, time, room and teachers; it is found by its document
 * id, so it is not made again. A class that has started is left alone. A
 * student staff put on a class counts as a booking. A substitute who is not
 * free at the schedule's new time, or a class of the schedule that was moved
 * there, keeps the class at its old time, flagged (`kept`: [{date,
 * reasons}]). A class that cannot be made at all because one of its own
 * schedule was moved there and has its teacher or room is in `kept` too, with
 * `missing: true`, and the admins are told once. Sessions on days the schedule no longer meets go through
 * [leaveOldDay] (`cancelled` counts them); one it cancelled, or one that went
 * when the schedule was switched off, starts afresh when the schedule meets
 * that day again. Then books the students whose voucher has that schedule as
 * its class day, and the waiting list.
 */
async function generateSessionsNow({scheduleIds = null, nowMs = Date.now()} = {}) {
  const today = sched.jakartaDate(nowMs);
  const snap = scheduleIds ?
    await Promise.all(scheduleIds.map((id) => db.collection(SCHEDULES).doc(id).get())) :
    (await db.collection(SCHEDULES).where("active", "==", true).get()).docs;
  let created = 0;
  let updated = 0;
  let booked = 0;
  let cancelled = 0;
  const kept = [];
  // class_changes.js requires this file, so it is loaded here, not at the top.
  const {dateContext, personOf, placeReasons} = require("./class_changes");
  const settings = await schedulingSettings();
  // Owner 2026-11-23: holidays are shown on the session; a day the admin
  // closed gets its sessions as cancelled.
  const days = await dayStates(today, sched.addDays(today, 14));
  // Classes that are the weekly class of a coming day but were before today.
  const early = docRows(await db.collection(CLASS_SESSIONS).where("standsFor", ">=", today).get())
      .filter((x) => String(x.sessionDate || "") < today);
  for (const doc of snap) {
    if (!doc.exists) continue;
    const s = {id: doc.id, ...(doc.data() || {})};
    if (s.active === false) continue;
    const daysOff = new Set((await db.collection(DAYS_OFF)
        .where("teacherId", "==", s.teacherId).get()).docs
        .map((d) => (d.data() || {}).date));
    const own = docRows(await db.collection(CLASS_SESSIONS).where("scheduleId", "==", s.id)
        .where("sessionDate", ">=", today).get());
    for (const x of own) {
      if (x.status === "cancelled" || x.moved === true || sched.sessionDates(s, x.sessionDate, 1).length) continue;
      if (await leaveOldDay(db.collection(CLASS_SESSIONS).doc(x.id), nowMs) === "cancelled") cancelled += 1;
    }
    // Its sessions that were moved: one may already sit where the schedule
    // meets now (the class was moved first, the schedule after).
    const movedOnes = [...own, ...early.filter((x) => x.scheduleId === s.id)].filter((x) => x.moved === true);
    for (const x of movedOnes) {
      const day = sched.dayStoodFor(x, s);
      const ref = db.collection(CLASS_SESSIONS).doc(x.id);
      if (!day && x.standsFor && x.status !== "cancelled") {
        // It was the class of a day the schedule leaves: as an ordinary one.
        if (await leaveOldDay(ref, nowMs, x.standsFor) === "cancelled") {
          cancelled += 1;
          x.status = "cancelled";
        }
      }
      if (!day || (x.standsFor === day && x.scheduleChanged !== true)) continue;
      await db.runTransaction(async (tx) => {
        const now = await tx.get(ref);
        // Moved again just now: that change decides.
        if (now.exists && sched.dayStoodFor({id: x.id, ...now.data()}, s) === day) {
          tx.update(ref, {standsFor: day, scheduleChanged: FieldValue.delete()});
        }
      });
      x.standsFor = day;
    }
    // Why the schedule's own class cannot be at its time on [date]: one that
    // was moved there has the teacher or the room.
    const ownClash = (id, date, f) => sched.dateConflicts({id, date, startMinutes: f.startMinutes,
      endMinutes: f.endMinutes, room: f.room, teachers: [{id: f.teacherId, name: f.teacherName},
        ...f.coTeacherIds.map((t, i) => ({id: t, name: f.coTeacherNames[i]}))]},
    {sessions: movedOnes.filter((x) => x.sessionDate === date)});
    for (const date of sched.sessionDates(s, today, 14)) {
      const ref = db.collection(CLASS_SESSIONS).doc(sched.sessionIdFor(s.id, date));
      let clash = [];
      let missing = false;
      const res = await db.runTransaction(async (tx) => {
        clash = [];
        missing = false;
        const cur = await tx.get(ref);
        const fields = {
          scheduleId: s.id, teacherId: s.teacherId, teacherName: s.teacherName || "",
          coTeacherIds: s.coTeacherIds || [], coTeacherNames: s.coTeacherNames || [],
          sessionDate: date, sessionTitle: s.className, startMinutes: s.startMinutes,
          endMinutes: s.endMinutes, capacity: s.capacity, room: s.room, level: s.level || "",
          mode: "offline",
        };
        const day = days[date] || {};
        // 2026-12-27: a class moved here from a day the schedule still meets
        // stands beside the ordinary one, unless they need the same teacher
        // or room.
        const standsIn = sched.stoodInFor(movedOnes, s, date);
        const cannotBeMade = () => {
          if (standsIn) return true;
          if (day.closed) return false; // made as cancelled: it takes no place
          clash = ownClash(ref.id, date, fields);
          missing = clash.length > 0;
          return missing;
        };
        const status = day.closed ? "cancelled" :
          (daysOff.has(date) ? "needs_teacher" : "scheduled");
        if (!cur.exists) {
          if (cannotBeMade()) return "same";
          tx.set(ref, {...fields, status,
            // classDayPending: nobody can be booked until it has a teacher.
            ...(status === "needs_teacher" ? {needsTeacherReason: "day_off", classDayPending: true} : {}),
            ...(day.name ? {holiday: day.name} : {}),
            ...(day.closed ? {cancelReason: "day_closed"} : {}),
            // Students and parents read generated sessions of every teacher.
            generated: true,
            bookedCount: 0, isOpen: !day.closed, isConcluded: false, registrationState: "open",
            createdAt: FieldValue.serverTimestamp()});
          return "created";
        }
        const c = cur.data() || {};
        // Owner 2026-12-15: seats the admin set on this one class stay.
        if (c.capacityOverride === true) fields.capacity = c.capacity;
        if (["ongoing", "done"].includes(tday.effectiveStatus(c, nowMs))) return "same";
        // Who is in the class; bookedCount misses the ones staff added.
        const people = async () => (await tx.get(db.collection("attendance")
            .where("sessionId", "==", ref.id))).docs.filter((d) => inClass(d.data()));
        if (c.status === "cancelled" && ["schedule_changed", "schedule_off"].includes(c.cancelReason)) {
          // The schedule meets that day again: as if it was made now.
          if (nowMs >= tday.atMs(date, s.startMinutes) || cannotBeMade()) return "same";
          const still = await people();
          const waits = status === "needs_teacher";
          const gone = FieldValue.delete();
          tx.update(ref, {...fields, status, isOpen: !day.closed, bookedCount: 0,
            cancelReason: day.closed ? "day_closed" : gone, ...(day.closed ? {} : {cancelledAt: gone}),
            needsTeacherReason: waits ? "day_off" : gone, classDayPending: waits ? true : gone,
            holiday: day.name || gone, substituteFor: gone, reminderSentAt: gone,
            minStudentsCheckedAt: gone, moved: gone, movedFrom: gone, standsFor: gone, wasOffList: gone,
            scheduleChanged: gone,
            updatedAt: FieldValue.serverTimestamp()});
          for (const d of still) {
            tx.update(d.ref, {sessionDate: date, startMinutes: s.startMinutes, endMinutes: s.endMinutes,
              teacherId: s.teacherId, sessionTitle: s.className});
          }
          return "created";
        }
        const keep = (...keys) => keys.forEach((k) => {
          if (c[k] === undefined) delete fields[k];
          else fields[k] = c[k];
        });
        // The substitute is the schedule's own teacher now: no longer one.
        const settled = Boolean(c.substituteFor) && c.moved !== true && c.teacherId === s.teacherId;
        if (c.moved === true) {
          keep("sessionDate", "startMinutes", "endMinutes", "room", "teacherId", "teacherName",
              "coTeacherIds", "coTeacherNames");
        } else if (c.substituteFor && !settled) {
          keep("teacherId", "teacherName");
          const names = s.coTeacherNames || [];
          fields.coTeacherNames = names.filter((_, i) => (s.coTeacherIds || [])[i] !== c.teacherId);
          fields.coTeacherIds = (s.coTeacherIds || []).filter((id) => id !== c.teacherId);
        }
        const list = (x) => JSON.stringify(x || []);
        const changed = ["startMinutes", "endMinutes", "room", "capacity", "level",
          "teacherId", "sessionTitle"].some((k) => c[k] !== fields[k] && k in fields) ||
          list(c.coTeacherIds) !== list(fields.coTeacherIds);
        const clear = {
          ...(c.scheduleChanged === undefined ? {} : {scheduleChanged: FieldValue.delete()}),
          ...(settled ? {substituteFor: FieldValue.delete()} : {}),
        };
        if (!changed) {
          if (Object.keys(clear).length) tx.update(ref, clear);
          return "same";
        }
        const unbooked = (Number(c.bookedCount) || 0) === 0 && !(await people()).length;
        const retimed = c.startMinutes !== fields.startMinutes || c.endMinutes !== fields.endMinutes;
        if (unbooked && c.moved !== true && c.status !== "cancelled") {
          // saveSchedule checked the other classes, not the schedule's own.
          clash = ownClash(ref.id, date, fields);
        }
        if (unbooked && !clash.length && c.substituteFor && !settled && retimed &&
            (c.status || "scheduled") === "scheduled") {
          // saveSchedule checked the schedule's own teachers, not this one.
          const sub = await tx.get(db.collection(USERS).doc(c.teacherId));
          const ctx = await dateContext(date, settings, (q) => tx.get(q));
          clash = placeReasons(ref.id, {date, startMinutes: fields.startMinutes,
            endMinutes: fields.endMinutes, room: ""},
          [personOf(c.teacherId, sub.exists ? sub.data() || {} : null, settings)], ctx);
        }
        if (unbooked && !clash.length) {
          // The schedule's own teacher may be off, or no longer be, that day.
          const waiting = c.status === "needs_teacher" && (c.needsTeacherReason || "day_off") === "day_off";
          const off = fields.teacherId === s.teacherId && c.moved !== true && daysOff.has(date);
          const life = off && (c.status || "scheduled") === "scheduled" ?
            {status: "needs_teacher", needsTeacherReason: "day_off"} :
            waiting && !off && fields.teacherId !== c.teacherId ?
              {status: "scheduled", needsTeacherReason: FieldValue.delete()} : {};
          tx.update(ref, {...fields, ...clear, ...life, updatedAt: FieldValue.serverTimestamp()});
          return life.status === "scheduled" && c.classDayPending === true ? "found" : "updated";
        }
        tx.update(ref, {scheduleChanged: true, updatedAt: FieldValue.serverTimestamp()});
        return "flagged";
      });
      if (clash.length) {
        kept.push({date, reasons: clash, ...(missing ? {missing: true} : {})});
        if (missing) await tellNotMade(ref.id, s, date, clash);
      }
      if (res === "created") created += 1;
      if (res === "updated" || res === "found") updated += 1;
      if (res === "found") booked += await bookPendingClassDay(ref, nowMs);
      if (res === "created" && !(days[date] || {}).closed) {
        booked += await bookAgain(ref, nowMs);
      }
    }
  }
  logger.info(`generateSessions: ${created} created, ${updated} updated, ${booked} booked, ` +
    `${cancelled} cancelled (schedule changed), ` +
    `${kept.length} kept their old time or were not made (new time taken)`);
  return {created, updated, booked, cancelled, kept};
}

/**
 * A moved class left [date], or was cancelled there: it may have been what kept
 * the weekly class of its schedule from being made. Never throws: the caller's
 * own change is stored already.
 */
async function makeLeftOut(scheduleId, date) {
  if (!scheduleId || !date) return;
  try {
    const own = await db.collection(CLASS_SESSIONS).doc(sched.sessionIdFor(scheduleId, date)).get();
    const c = own.exists ? own.data() || {} : null;
    const missing = !c || (c.status === "cancelled" && ["schedule_changed", "schedule_off"].includes(c.cancelReason));
    if (missing) await generateSessionsNow({scheduleIds: [scheduleId]});
  } catch (err) {
    logger.error(`makeLeftOut ${scheduleId} ${date}`, err);
  }
}

/** The admins hear once that a weekly class is not made on [date]. */
async function tellNotMade(sessionId, s, date, reasons) {
  const say = (id) => reasons.map((r) => id ? r.textId : r.text).join(" ");
  const at = `${sched.clock(s.startMinutes)}–${sched.clock(s.endMinutes)}`;
  try {
    // One id per class: the weekly job runs again before that day.
    await db.collection(NOTIFICATIONS).doc(`not_made_${sessionId}`).create({kind: "session",
      title: "A weekly class was not made", titleId: "Kelas mingguan tidak dibuat",
      body: `${s.className || "Class"} on ${sched.dateLabel(date)} ${at}: ${say(false)}`,
      bodyId: `${s.className || "Kelas"} pada ${sched.dateLabel(date, true)} ${at}: ${say(true)}`,
      forRole: "admin", userId: "", targetRoute: "/admin/timetable", read: false,
      createdAt: FieldValue.serverTimestamp()});
  } catch (err) {
    if (err.code !== 6 && err.code !== "already-exists") logger.error(`tellNotMade ${sessionId}`, err);
  }
}

// ---------------------------------------------------------------------------
// Owner 2026-11-23: Indonesian holidays on the calendar, days the admin
// closes (vacation), and announcements students and teachers see at home.
const HOLIDAYS = "holidays";
const ANNOUNCEMENTS = "announcements";
const holidaysId = require("./holidays_id");

/** `holidays/{date}` for every listed holiday from today; decisions kept. */
async function importHolidaysNow(nowMs = Date.now()) {
  let added = 0;
  for (const h of holidaysId.holidaysFrom(sched.jakartaDate(nowMs))) {
    const ref = db.collection(HOLIDAYS).doc(h.date);
    const snap = await ref.get();
    if (snap.exists) continue;
    await ref.set({date: h.date, name: h.name, kind: h.kind, decision: "",
      createdAt: FieldValue.serverTimestamp()});
    added += 1;
  }
  return {added};
}

/** date → {name, closed} for the days between [from] and [to]. */
async function dayStates(from, to) {
  const snap = await db.collection(HOLIDAYS).where("date", ">=", from)
      .where("date", "<=", to).get();
  const out = {};
  for (const d of snap.docs) {
    const h = d.data() || {};
    out[h.date || d.id] = {name: h.name || "", closed: h.decision === "closed"};
  }
  return out;
}

/**
 * Books one student into the upcoming generated sessions of [scheduleId]
 * (a voucher just got that class day). A refusal (full, no sessions left,
 * already booked) skips that session. A class that waits for a teacher keeps
 * its bookings, so this student is booked into it too; one made on the day
 * off (`classDayPending`) books everybody once it has a teacher.
 */
async function bookClassDayForStudent(studentId, scheduleId, nowMs = Date.now()) {
  const today = sched.jakartaDate(nowMs);
  const snap = await db.collection(CLASS_SESSIONS).where("scheduleId", "==", scheduleId).get();
  const upcoming = snap.docs.filter((d) => {
    const x = d.data() || {};
    const st = x.status || "scheduled";
    return String(x.sessionDate || "") >= today &&
      (st === "scheduled" || (st === "needs_teacher" && x.classDayPending !== true)) &&
      nowMs < tday.atMs(x.sessionDate, x.startMinutes);
  }).sort((a, b) => String(a.data().sessionDate).localeCompare(String(b.data().sessionDate)));
  let n = 0;
  for (const d of upcoming) {
    try {
      await bookSessionTx(studentId, d.id, nowMs, "class_day", {noTeacherYet: true});
      n += 1;
    } catch (err) {
      logger.info(`class day booking refused: ${studentId} ${d.id}: ${err.message}`);
    }
  }
  return n;
}

/**
 * A session made on its teacher's day off could book nobody. Now that it has
 * a teacher, its class-day students are booked, once.
 */
async function bookPendingClassDay(ref, nowMs = Date.now()) {
  const s = (await ref.get()).data() || {};
  if (s.classDayPending !== true || s.status !== "scheduled") return 0;
  // The mark goes last: when the booking stops halfway, the next call goes on
  // with it (a student who is booked already is refused, not booked twice).
  const n = await bookClassDayStudents(s.scheduleId, ref.id, nowMs);
  await ref.update({classDayPending: FieldValue.delete()});
  return n;
}

/** Books the students whose active voucher has [scheduleId] as class day. */
async function bookClassDayStudents(scheduleId, sessionId, nowMs) {
  if (!scheduleId) return 0; // a one-off class is nobody's class day
  const terms = await db.collection(CLASS_TERMS).where("classDay", "==", scheduleId)
      .where("status", "==", "active").get();
  let n = 0;
  for (const t of terms.docs) {
    const studentId = (t.data() || {}).studentId;
    if (!studentId) continue;
    try {
      await bookSessionTx(studentId, sessionId, nowMs, "class_day");
      n += 1;
    } catch (err) {
      logger.info(`class day booking refused: ${studentId} ${sessionId}: ${err.message}`);
    }
  }
  return n;
}

/**
 * A class that runs (again): books its class-day students, then the waiting
 * list. One that waits for a teacher, or is off the students' booking list,
 * keeps its waiting list as it is.
 */
async function bookAgain(ref, nowMs) {
  const s = (await ref.get()).data() || {};
  if (s.status !== "scheduled") return 0;
  const n = await bookClassDayStudents(s.scheduleId, ref.id, nowMs);
  return n + (sched.onBookingList(s) ? await fillFromWaitlist(ref.id) : 0);
}

/**
 * One booking, in one transaction: the checks of `bookingRefusal`, then the
 * attendance doc, the seat and the voucher's booked count. [via]: `student`
 * and `waitlist` need a class on the students' booking list, `class_day` is
 * the centre's own booking; [noTeacherYet] also books a class that waits for
 * a teacher.
 */
async function bookSessionTx(studentId, sessionId, nowMs, via, {noTeacherYet = false} = {}) {
  const sessionRef = db.collection(CLASS_SESSIONS).doc(sessionId);
  const attRef = db.collection("attendance").doc(`${sessionId}_${studentId}`);
  const [userSnap, termsSnap, mineSnap] = await Promise.all([
    db.collection(USERS).doc(studentId).get(),
    db.collection(CLASS_TERMS).where("studentId", "==", studentId).get(),
    db.collection("attendance").where("studentId", "==", studentId)
        .where("booked", "==", true).get(),
  ]);
  // A deleted account keeps its vouchers, also one with a class day.
  if (!userSnap.exists) {
    throw new HttpsError("not-found", "Student not found.", {reason: "no_student"});
  }
  const user = userSnap.data() || {};
  return db.runTransaction(async (tx) => {
    const sSnap = await tx.get(sessionRef);
    if (!sSnap.exists) throw new HttpsError("not-found", "Session not found.");
    const session = sSnap.data() || {};
    const att = await tx.get(attRef);
    if (att.exists && !bookingWentBack(att.data())) {
      throw new HttpsError("already-exists", "Already booked.", {reason: "already"});
    }
    const terms = termsSnap.docs.map((d) => ({id: d.id, ...(d.data() || {})}));
    const term = sched.termForBooking(terms, session.sessionDate);
    const termSnap = term ? await tx.get(db.collection(CLASS_TERMS).doc(term.id)) : null;
    const freshTerm = termSnap && termSnap.exists ? {id: term.id, ...termSnap.data()} : null;
    const others = mineSnap.docs.map((d) => d.data() || {})
        .filter((a) => a.sessionDate === session.sessionDate);
    // Owner 2026-12-04: a student or parent books today and tomorrow only;
    // class-day and waiting-list bookings are made by the centre.
    const asked = noTeacherYet && session.status === "needs_teacher" ?
      {...session, status: "scheduled"} : session;
    const refusal = sched.bookingRefusal(asked, freshTerm || terms.find(
        (t) => (t.status || "active") === "active") || null, others, nowMs,
    {studentLevel: user.level || "", onList: via !== "class_day",
      ...(via === "student" ? {maxDate: sched.bookingMaxDate(nowMs)} : {})});
    if (refusal) {
      throw new HttpsError("failed-precondition", `Cannot book: ${refusal}.`, {reason: refusal});
    }
    tx.set(attRef, {
      sessionId, studentId, teacherId: session.teacherId || "",
      sessionDate: session.sessionDate, sessionTitle: session.sessionTitle || "",
      startMinutes: session.startMinutes, endMinutes: session.endMinutes,
      attended: false, booked: true, joinedBy: "student", bookedVia: via,
      ...(nowMs >= tday.atMs(session.sessionDate, session.startMinutes) ? {lateJoin: true} : {}),
      studentName: latinName(user), classTermId: freshTerm.id, sessionCredited: false,
      // Owner 2026-12-01: classmates see the Chinese name.
      studentNameChinese: String(user.nameChinese || "").trim(),
      joinedAt: FieldValue.serverTimestamp(),
    });
    tx.update(sessionRef, {bookedCount: FieldValue.increment(1)});
    tx.update(termSnap.ref, {sessionsBooked: FieldValue.increment(1)});
    tx.set(db.collection(NOTIFICATIONS).doc(), {
      kind: "session", title: "Class booked",
      body: `${session.sessionTitle || "Class"} · ${session.sessionDate} ` +
        `${sched.clock(session.startMinutes)}`,
      titleId: "Kelas sudah dipesan",
      bodyId: `${session.sessionTitle || "Kelas"} · ${session.sessionDate} ` +
        `${sched.clock(session.startMinutes)}`,
      forRole: "student", userId: studentId, targetRoute: "/student",
      read: false, createdAt: FieldValue.serverTimestamp(),
    });
    return {booked: true, termId: freshTerm.id};
  });
}

/** Who may book or cancel for [studentId]: the student or a linked parent. */
async function requireBookingCaller(request, studentId) {
  const {uid, profile} = await requireCaller(request);
  const target = String(studentId || "").trim() || uid;
  const role = profile.role || "student";
  if (role === "student" && target === uid) return target;
  if (role === "parent" && (profile.studentIds || []).includes(target)) return target;
  throw new HttpsError("permission-denied", "You can only book for yourself or your child.",
      {reason: "not-yours"});
}

// ---------------------------------------------------------------------------
// Owner 2026-11-24: the waiting list of a full class. A student (or a linked
// parent) joins `waitlist/{sessionId}_{studentId}`; when a seat opens (a
// cancellation, a student removed, more seats) the first one who can still
// be booked is booked automatically and told. Functions write; the student,
// the parent and staff read.
// ---------------------------------------------------------------------------
const WAITLIST = "waitlist";

/** `bookingRefusal` codes in the Indonesian notice of a seat that opened. */
const NOT_BOOKED_ID = {
  no_sessions: "sesi voucher Anda habis",
  expired: "voucher Anda sudah berakhir",
  overlap: "Anda punya kelas lain pada jam itu",
  level: "level kelas ini berbeda",
  needs_teacher: "kelas ini belum punya guru",
};

/** Books the first waiting students into the free seats of [sessionId]. */
async function fillFromWaitlist(sessionId) {
  const snap = await db.collection(WAITLIST).where("sessionId", "==", sessionId).get();
  const queue = snap.docs.sort((a, b) => {
    const ta = (a.data().createdAt && a.data().createdAt.toMillis()) || 0;
    const tb = (b.data().createdAt && b.data().createdAt.toMillis()) || 0;
    return ta - tb;
  });
  if (!queue.length) return 0;
  // The class as it is now: its time may have changed since they joined.
  const s = (await db.collection(CLASS_SESSIONS).doc(sessionId).get()).data() || {};
  let booked = 0;
  for (const d of queue) {
    const w = {...d.data(), sessionTitle: s.sessionTitle, sessionDate: s.sessionDate,
      startMinutes: s.startMinutes};
    try {
      await bookSessionTx(w.studentId, sessionId, Date.now(), "waitlist");
      await d.ref.delete();
      booked += 1;
      await db.collection(NOTIFICATIONS).add({kind: "session",
        title: "A seat opened for you",
        body: `You were on the waiting list of ${w.sessionTitle || "a class"} ` +
          `(${w.sessionDate} ${sched.clock(w.startMinutes || 0)}) and are now booked.`,
        titleId: "Ada kursi untuk Anda",
        bodyId: `Anda ada di daftar tunggu ${w.sessionTitle || "sebuah kelas"} ` +
          `(${w.sessionDate} ${sched.clock(w.startMinutes || 0)}) dan sekarang sudah terdaftar.`,
        forRole: "student", userId: w.studentId, targetRoute: "/student", read: false,
        createdAt: FieldValue.serverTimestamp()});
    } catch (err) {
      const reason = err && err.details && err.details.reason;
      if (reason === "full") break;
      // Two triggers close together: the other run booked them already.
      if (reason === "already") {
        await d.ref.delete();
        continue;
      }
      // Cannot be booked any more (no sessions left, a clash, too late):
      // off the list, and told.
      await d.ref.delete();
      if (reason !== "too_late" && reason !== "closed") {
        await db.collection(NOTIFICATIONS).add({kind: "session",
          title: "A seat opened, but we could not book you",
          body: `${w.sessionTitle || "A class"} (${w.sessionDate}): ${reason || "refused"}.`,
          titleId: "Ada kursi, tetapi Anda belum bisa didaftarkan",
          bodyId: `${w.sessionTitle || "Sebuah kelas"} (${w.sessionDate}): ` +
            `${NOT_BOOKED_ID[reason] || "pesanan ditolak"}.`,
          forRole: "student", userId: w.studentId, targetRoute: "/student", read: false,
          createdAt: FieldValue.serverTimestamp()});
      }
    }
  }
  return booked;
}

// ---------------------------------------------------------------------------
// Build 7 (docs/PLAN.md §4): the teaching day. Confirmation and change
// requests, check-in with server time, the close in ONE idempotent
// transaction that writes the voucher ledger (VC-01, VC-02, VC-03),
// substitutes and cancellations, reminders and late / unclosed flags, the
// monthly recap and reconciliation (VC-05). Pure logic in teaching_day.js.
// ---------------------------------------------------------------------------
const tday = require("./teaching_day");
const CHANGE_REQUESTS = "schedule_change_requests";
const TEACHER_RECAPS = "teacher_recaps";

async function requireSessionStaff(request, session) {
  const caller = await requireStaff(request);
  if (caller.profile.role !== "admin" && session.teacherId !== caller.uid &&
      !(session.coTeacherIds || []).includes(caller.uid)) {
    throw new HttpsError("permission-denied", "This is another teacher's session.",
        {reason: "not-yours"});
  }
  return caller;
}

async function loadSession(id) {
  const sid = String(id || "").trim();
  if (!sid || sid.includes("/")) throw new HttpsError("invalid-argument", "sessionId is required.");
  const ref = db.collection(CLASS_SESSIONS).doc(sid);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Session not found.");
  return {ref, session: snap.data() || {}};
}

/**
 * Cancels one session in a transaction: every open booking comes back
 * (`sessionsBooked - 1`, the attendance doc `cancelled`), the teacher's
 * month recap counts it, the students are told to pick another session.
 * @return {Promise<number>} how many bookings were returned
 */
const CANCEL_TEXT = {
  day_closed: ["The centre is closed that day.", "Pusat belajar tutup pada hari itu."],
  too_few: ["Not enough students booked it.", "Jumlah murid yang memesan kurang."],
};

async function cancelSessionCore(ref, session, reason = "") {
  const atts = await db.collection("attendance").where("sessionId", "==", ref.id).get();
  const told = await db.runTransaction(async (tx) => {
    const cur = (await tx.get(ref)).data() || {};
    if (cur.status === "cancelled" || cur.status === "done" || cur.isConcluded === true) {
      return null;
    }
    const rows = [];
    for (const d of atts.docs) {
      const a = (await tx.get(d.ref)).data() || {};
      if (a.booked !== true || a.sessionCredited === true || a.closed === true ||
        a.status === "cancelled") continue;
      const tRef = a.classTermId ? db.collection(CLASS_TERMS).doc(a.classTermId) : null;
      rows.push({d, a, t: tRef ? await tx.get(tRef) : null});
    }
    const recapRef = db.collection(TEACHER_RECAPS)
        .doc(`${cur.teacherId || ""}_${tday.monthKey(cur.sessionDate)}`);
    const recap = await tx.get(recapRef);
    const minus = {};
    for (const {d, a, t} of rows) {
      tx.update(d.ref, {status: "cancelled", booked: false});
      if (t && t.exists) minus[a.classTermId] = {ref: t.ref, t: t.data() || {}, n: (minus[a.classTermId] || {n: 0}).n + 1};
    }
    for (const {ref: tRef, t, n} of Object.values(minus)) {
      tx.update(tRef, {sessionsBooked: Math.max(0, (Number(t.sessionsBooked) || 0) - n)});
    }
    tx.update(ref, {status: "cancelled", isOpen: false, bookedCount: 0,
      // Off the students' list already: it stays off when the day opens again.
      ...(cur.isOpen === false ? {wasOffList: true} : {}),
      ...(reason ? {cancelReason: reason} : {}),
      cancelledAt: FieldValue.serverTimestamp()});
    const r = recap.exists ? recap.data() || {} : {};
    tx.set(recapRef, {teacherId: cur.teacherId || "", teacherName: cur.teacherName || "",
      month: tday.monthKey(cur.sessionDate), cancelled: (Number(r.cancelled) || 0) + 1,
      updatedAt: FieldValue.serverTimestamp()}, {merge: true});
    return rows.map((x) => x.a.studentId);
  });
  if (told === null) return 0;
  const batch = db.batch();
  const [why, whyId] = (CANCEL_TEXT[reason] || ["", ""]).map((x) => x && ` ${x}`);
  for (const sid of told) {
    batch.set(db.collection(NOTIFICATIONS).doc(), {kind: "session", title: "Class cancelled",
      body: `${session.sessionTitle || "Class"} ${session.sessionDate} ` +
        `${sched.clock(session.startMinutes)} is cancelled.${why} Your session is back; book another.`,
      titleId: "Kelas dibatalkan",
      bodyId: `${session.sessionTitle || "Kelas"} ${session.sessionDate} ` +
        `${sched.clock(session.startMinutes)} dibatalkan.${whyId} Sesi Anda kembali; pesan kelas lain.`,
      forRole: "student", userId: sid, targetRoute: "/student", read: false,
      createdAt: FieldValue.serverTimestamp()});
  }
  if (told.length) await batch.commit();
  return told.length;
}

/** A schedule switched off (or deleted): its future sessions are cancelled the
 * same way. Their reason lets them come back when it is switched on again. */
async function cancelFutureSessions(scheduleId, nowMs = Date.now()) {
  const today = sched.jakartaDate(nowMs);
  const snap = await db.collection(CLASS_SESSIONS).where("scheduleId", "==", scheduleId).get();
  let n = 0;
  for (const d of snap.docs) {
    const s = d.data() || {};
    if (String(s.sessionDate || "") < today) continue;
    // A class that has already started today (owner 2026-11-23) is left alone.
    if (!["scheduled", "needs_teacher"].includes(tday.effectiveStatus(s, nowMs))) continue;
    await cancelSessionCore(d.ref, s, "schedule_off");
    n += 1;
  }
  return n;
}

/**
 * The teaching-day pass over yesterday's and today's sessions: reminders
 * an hour before (once), late check-in (once, one admin notice), unclosed
 * two hours after the end.
 */
async function teachingDayPass({nowMs = Date.now(), reminders = true, flags = true} = {}) {
  const today = sched.jakartaDate(nowMs);
  const yesterday = sched.addDays(today, -1);
  const snap = await db.collection(CLASS_SESSIONS)
      .where("sessionDate", "in", [yesterday, today]).get();
  const out = {reminders: 0, started: 0, late: 0, unclosed: 0, tooFew: 0};
  const settings = await schedulingSettings();
  for (const d of snap.docs) {
    const s = d.data() || {};
    if (flags) {
      // Owner 2026-11-23: too few students close the class N hours before.
      const decision = tday.minStudentsDecision(s, nowMs,
          {minStudents: settings.minStudents, hours: settings.minStudentsHours});
      if (decision === "keep") {
        await d.ref.update({minStudentsCheckedAt: FieldValue.serverTimestamp()});
      } else if (decision === "cancel") {
        await d.ref.update({minStudentsCheckedAt: FieldValue.serverTimestamp()});
        await cancelSessionCore(d.ref, s, "too_few");
        const teachers = sched.teachersOf(s);
        const batch = db.batch();
        const body = `${s.sessionTitle || "A class"} ${s.sessionDate} ` +
          `${sched.clock(s.startMinutes)}: ${Number(s.bookedCount) || 0} booked, fewer than ` +
          `${settings.minStudents}. The class is closed.`;
        const base = {kind: "session", title: "Class closed: too few students", body,
          titleId: "Kelas ditutup: murid kurang",
          bodyId: `${s.sessionTitle || "Sebuah kelas"} ${s.sessionDate} ` +
            `${sched.clock(s.startMinutes)}: ${Number(s.bookedCount) || 0} murid memesan, kurang dari ` +
            `${settings.minStudents}. Kelas ditutup.`,
          read: false, createdAt: FieldValue.serverTimestamp()};
        for (const t of teachers) {
          batch.set(db.collection(NOTIFICATIONS).doc(), {...base, forRole: "teacher", userId: t,
            targetRoute: "/teacher/schedule"});
        }
        batch.set(db.collection(NOTIFICATIONS).doc(), {...base, forRole: "admin", userId: "",
          targetRoute: "/admin/timetable"});
        await batch.commit();
        out.tooFew += 1;
        continue;
      }
    }
    if (flags && s.generated === true && tday.autoStartDue(s, nowMs)) {
      // Owner 2026-11-23: the session starts by itself at its start time.
      const started = await db.runTransaction(async (tx) => {
        const cur = (await tx.get(d.ref)).data() || {};
        if (!tday.autoStartDue(cur, nowMs)) return false;
        tx.update(d.ref, {status: "ongoing", autoStartedAt: FieldValue.serverTimestamp()});
        return true;
      });
      if (started) {
        out.started += 1;
        s.status = "ongoing";
      }
    }
    if (reminders && tday.reminderDue(s, nowMs)) {
      // Claim the reminder in a transaction so two runs send it once.
      const claimed = await db.runTransaction(async (tx) => {
        const cur = (await tx.get(d.ref)).data() || {};
        if (!tday.reminderDue(cur, nowMs)) return false;
        tx.update(d.ref, {reminderSentAt: FieldValue.serverTimestamp()});
        return true;
      });
      if (claimed) {
        const atts = await db.collection("attendance").where("sessionId", "==", d.id).get();
        const batch = db.batch();
        const body = `${s.sessionTitle || "Class"} at ${sched.clock(s.startMinutes)}` +
          `${s.room ? ` in ${s.room}` : ""}.`;
        const base = {kind: "reminder", title: "Class in an hour", body,
          titleId: "Kelas satu jam lagi",
          bodyId: `${s.sessionTitle || "Kelas"} pukul ${sched.clock(s.startMinutes)}` +
            `${s.room ? ` di ${s.room}` : ""}.`,
          read: false, createdAt: FieldValue.serverTimestamp()};
        if (s.teacherId) {
          batch.set(db.collection(NOTIFICATIONS).doc(), {...base, forRole: "teacher",
            userId: s.teacherId, targetRoute: "/teacher"});
        }
        for (const a of atts.docs) {
          const ad = a.data() || {};
          if (ad.booked !== true || ad.status === "cancelled") continue;
          batch.set(db.collection(NOTIFICATIONS).doc(), {...base, forRole: "student",
            userId: ad.studentId || "", targetRoute: "/student"});
        }
        await batch.commit();
        out.reminders += 1;
      }
    }
    // Owner 2026-11-23: late check-in only matters with teacher readiness on.
    if (flags && settings.teacherReadiness && tday.lateCheckInDue(s, nowMs)) {
      const flagged = await db.runTransaction(async (tx) => {
        const cur = (await tx.get(d.ref)).data() || {};
        if (!tday.lateCheckInDue(cur, nowMs)) return false;
        tx.update(d.ref, {lateCheckIn: true});
        return true;
      });
      if (flagged) {
        await db.collection(NOTIFICATIONS).add({kind: "session", title: "Late check-in",
          body: `${s.teacherName || "A teacher"} has not checked in for ${s.sessionTitle || "a class"} ` +
            `(${s.sessionDate} ${sched.clock(s.startMinutes)}).`,
          titleId: "Guru belum absen",
          bodyId: `${s.teacherName || "Seorang guru"} belum absen untuk ` +
            `${s.sessionTitle || "sebuah kelas"} (${s.sessionDate} ${sched.clock(s.startMinutes)}).`,
          forRole: "admin", userId: "",
          targetRoute: "/admin/timetable", read: false, createdAt: FieldValue.serverTimestamp()});
        out.late += 1;
      }
    }
    if (flags && tday.unclosedDue(s, nowMs)) {
      await d.ref.update({unclosed: true});
      out.unclosed += 1;
    }
  }
  logger.info(`teachingDayPass: ${JSON.stringify(out)}`);
  return out;
}

/**
 * Build 2A leftover: a one-attempt exam the student opened and never
 * submitted closes itself once its clock (plus grace, plus 10 minutes) has
 * run out; an exam without a clock after 24 hours. No score is written.
 */
async function closeForgottenAttempts(nowMs = Date.now()) {
  const snap = await db.collection(EXERCISE_ATTEMPTS).get();
  let closed = 0;
  for (const d of snap.docs) {
    const a = d.data() || {};
    if (a.finishedAt) continue;
    const started = millisOf(a.startedAt);
    if (!started) continue;
    const limit = Number(a.timeLimitSeconds) || 0;
    const until = limit ? started + (limit + LATE_GRACE_SECONDS + 600) * 1000 :
      started + 24 * 3600 * 1000;
    if (nowMs < until) continue;
    // Close it once (a transaction, so a submit at the same moment wins or loses cleanly).
    const won = await db.runTransaction(async (tx) => {
      const cur = (await tx.get(d.ref)).data() || {};
      if (cur.finishedAt) return false;
      tx.update(d.ref, {finishedAt: FieldValue.serverTimestamp(), closedBy: "system",
        late: true});
      return true;
    });
    if (!won) continue;
    // Build 8: a zero result, the way a late test gets 0, so it shows in
    // the student's history and the teacher's lists.
    try {
      const exSnap = await db.collection(EXERCISES).doc(String(a.exerciseId || "")).get();
      const exercise = exSnap.exists ? exSnap.data() || {} : {};
      const items = exSnap.exists ? await loadPackageItems(exercise) : [];
      const scored = play.zeroed(play.scoreAttempt(items, {}, {skipNoKey: true}));
      await db.collection(EXERCISE_RESULTS).doc(`${d.id}_closed`).set({
        studentId: a.studentId || "",
        exerciseId: a.exerciseId || "",
        exerciseTitle: exercise.title || "",
        category: a.category || "",
        score: 0, correct: 0, total: scored.total, earned: 0, possible: scored.possible,
        points: scored.points,
        status: "final",
        openMarking: 0,
        bySkill: scored.bySkill,
        late: true,
        closedBy: "system",
        scoredBy: "server",
        submittedAt: FieldValue.serverTimestamp(),
      });
    } catch (err) {
      logger.error(`closeForgottenAttempts: zero result for ${d.id}`, err);
    }
    closed += 1;
  }
  if (closed) logger.info(`closeForgottenAttempts: closed ${closed}`);
  return closed;
}

// ---------------------------------------------------------------------------
// Build 8 (docs/PLAN.md §4, Must 2): the monthly centre report, written to
// `reports/{yyyyMM}` on the 1st at 01:00 Jakarta for the month before, and
// rebuilt by an admin for any month. Pure logic in reports.js.
// ---------------------------------------------------------------------------
const reportsLogic = require("./reports");
const REPORTS = "reports";

async function buildMonthlyReport(month) {
  const range = reportsLogic.monthRange(month);
  const from = Timestamp.fromMillis(range.fromMs);
  const to = Timestamp.fromMillis(range.toMs);
  const [users, invoices, attendance, exResults, testResults, recaps] = await Promise.all([
    db.collection(USERS).where("role", "==", "student").get(),
    db.collection("invoices").where("status", "==", "paid").get(),
    db.collection("attendance").where("sessionDate", ">=", range.fromDate)
        .where("sessionDate", "<=", range.toDate).get(),
    db.collection(EXERCISE_RESULTS).where("submittedAt", ">=", from)
        .where("submittedAt", "<", to).get(),
    db.collection(TEST_RESULTS).where("createdAt", ">=", from)
        .where("createdAt", "<", to).get(),
    db.collection(TEACHER_RECAPS).where("month", "==", month).get(),
  ]);
  const rows = (snap) => snap.docs.map((d) => ({id: d.id, ...(d.data() || {})}));
  const report = reportsLogic.buildReport({
    month,
    students: rows(users).map((u) => ({uid: u.id, createdAtMs: millisOf(u.createdAt),
      level: u.level || "", status: u.status || "", active: u.active})),
    invoices: rows(invoices).map((i) => ({status: i.status, amount: i.amount,
      paidAtMs: millisOf(i.paidAt)})),
    attendance: rows(attendance).map((a) => ({studentId: a.studentId,
      sessionDate: a.sessionDate, booked: a.booked, attendanceStatus: a.attendanceStatus,
      status: a.status})),
    exerciseResults: rows(exResults).map((x) => ({studentId: x.studentId,
      submittedAtMs: millisOf(x.submittedAt)})),
    testResults: rows(testResults).map((x) => ({studentId: x.studentId,
      createdAtMs: millisOf(x.createdAt)})),
    recaps: rows(recaps),
  });
  await db.collection(REPORTS).doc(month).set({...report,
    builtAt: FieldValue.serverTimestamp()});
  return report;
}


// ── Error alerts (2026-12-10) ──────────────────────────────────────────
// Every scheduled job runs through scheduledJob(name, …): it records a
// heartbeat in system_health/{name} (last success, or last failure with
// its message) and, when the job fails, rings the admins at once (at most
// every 12 hours per job). The daily healthCheck also catches jobs that
// stopped running (functions/health.js).
const SYSTEM_HEALTH = "system_health";

async function recordHeartbeat(name, error) {
  const ref = db.collection(SYSTEM_HEALTH).doc(name);
  const now = Date.now();
  const label = (health.JOBS[name] || {}).label || name;
  if (!error) {
    await ref.set({job: name, label, lastOkAt: FieldValue.serverTimestamp(), runs: FieldValue.increment(1)},
        {merge: true});
    return;
  }
  const message = String((error && (error.message || error)) || "unknown error").slice(0, 300);
  let ring = false;
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const last = snap.exists ? snap.data().lastAlertAt : null;
    ring = health.shouldAlert(last && last.toMillis ? last.toMillis() : null, now);
    tx.set(ref, {
      job: name,
      label,
      lastErrorAt: FieldValue.serverTimestamp(),
      lastError: message,
      failures: FieldValue.increment(1),
      ...(ring ? {lastAlertAt: FieldValue.serverTimestamp()} : {}),
    }, {merge: true});
  });
  if (ring) {
    await db.collection(NOTIFICATIONS).add({
      kind: "system",
      title: "A background job failed",
      body: `${label}: ${message}. Details on Centre settings → App errors.`,
      titleId: "Tugas otomatis gagal",
      bodyId: `${(health.JOBS[name] || {}).labelId || name}: ${message}. ` +
        "Lihat Pengaturan pusat belajar → Error aplikasi.",
      forRole: "admin", userId: "", targetRoute: "/admin/app-errors",
      read: false, createdAt: FieldValue.serverTimestamp(),
    });
  }
}

/**
 * onSchedule with a heartbeat. [name] is the exported function name.
 * @param {string} name
 * @param {string|Object} opts as for onSchedule
 * @param {function} fn the job
 * @return {*} the scheduled function
 */
function scheduledJob(name, opts, fn) {
  return onSchedule(opts, async (event) => {
    try {
      await fn(event);
    } catch (err) {
      logger.error(`${name} failed`, err);
      try {
        await recordHeartbeat(name, err);
      } catch (e) {
        logger.error(`${name}: heartbeat failed`, e);
      }
      throw err;
    }
    try {
      await recordHeartbeat(name, null);
    } catch (e) {
      logger.error(`${name}: heartbeat failed`, e);
    }
  });
}

module.exports = {
  ANNOUNCEMENTS,
  APP_URL,
  AUDIT_LOGS,
  AppUserLabel,
  BANK_SHEETS,
  BOOK_DESCRIPTION,
  BOOK_ITEM,
  CANCEL_TEXT,
  CHANGE_REQUESTS,
  CLASS_SESSIONS,
  CLASS_TERMS,
  DAYS_OFF,
  DEFAULT_PRICE_ITEMS,
  DEFAULT_TERM_VALID_DAYS,
  DISCARD_MESSAGES,
  EXERCISES,
  EXERCISE_ANSWERS,
  EXERCISE_ASSIGNMENTS,
  EXERCISE_ATTEMPTS,
  EXERCISE_MISTAKES,
  EXERCISE_RESULTS,
  FieldValue,
  HOLIDAYS,
  HSK_LEVELS,
  HttpsError,
  INVOICES,
  LATE_GRACE_SECONDS,
  LEADERBOARDS,
  LEVEL_PATHS,
  LEVEL_PROMOTIONS,
  LINK_CODES,
  MARKING_ITEMS,
  MIDTRANS_SERVER_KEY,
  MIDTRANS_SNAP_URL,
  MISTAKE_SESSIONS,
  NOTIFICATIONS,
  PAYMENT_PROOFS,
  PLACEMENT_CONTACTS,
  PLACEMENT_RESULTS,
  PROGRESS_NOTES,
  PROGRESS_SUMMARY,
  PROMOTION_PROGRESS,
  PUSH_TOKENS,
  QUESTION_BANK,
  RATE_LIMITS,
  REPORTS,
  SCHEDULES,
  SCHEDULE_LOCKS,
  SETTINGS,
  STUDENT_PROGRESS,
  SUBMIT_WAIT_MS,
  TEACHER_RECAPS,
  TEST_ATTEMPTS,
  TEST_CODES,
  TEST_RESULTS,
  TEST_SESSIONS,
  Timestamp,
  USERS,
  VOUCHER_COUNTERS,
  VOUCHER_HISTORY,
  WAITLIST,
  WRONG_TOKEN_MAX,
  WRONG_TOKEN_MAX_PER_ADDRESS,
  WRONG_TOKEN_WINDOW_MS,
  activeStudentIds,
  activeTeacher,
  advanceExpiredParts,
  assertNotTokenBlocked,
  assignmentReminders,
  bookClassDayForStudent,
  bookAgain,
  bookClassDayStudents,
  bookPendingClassDay,
  bookSessionTx,
  buildMonthlyReport,
  cancelFutureSessions,
  cancelSessionCore,
  checkResult,
  cleanPlacementResultsNow,
  clientAddress,
  clientIp,
  closeForgottenAttempts,
  creditPaidInvoice,
  crypto,
  currentSitting,
  dailyProgressPass,
  dayStates,
  db,
  defineSecret,
  deleteAccountCore,
  cleanDeletedStudents,
  deletePreviewAccount,
  closePreviewsOf,
  docRows,
  expireVouchersNow,
  fillFromWaitlist,
  findPriceItem,
  finishSession,
  freshResultCode,
  generateSessionsNow,
  getAuth,
  getFirestore,
  getMessaging,
  getStorage,
  holidaysId,
  importHolidaysNow,
  initializeApp,
  isActiveTeacher,
  isApprovedStatus,
  isLate,
  isPreviewRole,
  latinName,
  linkedTermSnap,
  listIndex,
  loadAssignedPackage,
  loadPackageItems,
  loadPlacementCode,
  loadPricing,
  loadSession,
  makeLeftOut,
  loadTestCode,
  loadTestParts,
  logger,
  markCountingSittings,
  marking,
  millisOf,
  msOf,
  nextVoucherCode,
  normalizeCode,
  notifyInvoicePaid,
  onCall,
  onDocumentCreated,
  onDocumentUpdated,
  onDocumentWritten,
  onRequest,
  onSchedule,
  scheduledJob,
  recordHeartbeat,
  SYSTEM_HEALTH,
  opensVoucher,
  packageCategory,
  paidAuditDetail,
  partEndsAt,
  partPayload,
  partSkillIsListening,
  payments,
  placement,
  placementResultByCode,
  placementSummary,
  play,
  previewableRole,
  progress,
  promo,
  promotionMinCodes,
  rankOn,
  recordWrongToken,
  recordingOf,
  refreshProgressSummary,
  reindexExercise,
  reindexSheet,
  remainingSecondsOf,
  reminders,
  removeVoucherWithInvoice,
  reportsLogic,
  requireAdmin,
  requireBookingCaller,
  requireAudit,
  requireCaller,
  requireSessionStaff,
  requireStaff,
  requireStudent,
  rosterInputs,
  safeRefresh,
  sched,
  scheduleContext,
  scheduleFromInput,
  schedulingSettings,
  sessionForToken,
  sheetDocData,
  sheetItems,
  sittingId,
  stampAssignments,
  studentIdOfEvent,
  syncLeaderboardEntry,
  syncPlacement,
  syncPromotion,
  tday,
  teacherContext,
  teachingDayPass,
  testFacts,
  tests,
  throttle,
  timeLimitSeconds,
  uniqueById,
  userSearch,
  visitorAttempt,
  visitorResultView,
  visitorWhatsapp,
  withPriceItem,
  writeAudit,
  writePlacementResult,
  writeTestResult,
  wrongTokenRef,
};
