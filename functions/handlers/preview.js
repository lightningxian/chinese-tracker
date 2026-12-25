"use strict";

// Preview (owner 2026-12-22): an admin looks at the app as a student, a
// teacher or a parent (2026-12-23) does. The admin owns a few preview accounts
// (role preview_student / preview_teacher / preview_parent); the app signs in
// to one of them on a second Firebase app, with a one-time password made here,
// for at most four hours. The account can stand for a real person
// (`previewOf`): it then reads what that person reads.
// What keeps it harmless is elsewhere: firestore.rules gives the role reads
// only, and requireCaller refuses it everywhere but on a short list
// (functions/test_preview.js proves both lists).
const {
  FieldValue,
  HttpsError,
  Timestamp,
  USERS,
  crypto,
  db,
  deletePreviewAccount,
  getAuth,
  isPreviewRole,
  latinName,
  logger,
  millisOf,
  onCall,
  previewableRole,
  requireAdmin,
  requireAudit,
  userSearch,
  writeAudit,
} = require("../shared");
const {docIdArg} = require("../exercise_data");

const MAX_ACCOUNTS = 6;
const OPEN_MS = 4 * 60 * 60 * 1000;
const EMAIL_DOMAIN = "@preview.easy-study.id";
const NAMES = {student: "Admin Student", teacher: "Admin Teacher", parent: "Admin Parent"};

/** 32 characters; given to the admin's app once, never logged or stored. */
const randomPassword = () => crypto.randomBytes(24).toString("base64url");

function kindArg(value) {
  if (typeof value !== "string" || !Object.hasOwn(NAMES, value)) {
    throw new HttpsError("invalid-argument", "kind is student, teacher or parent.");
  }
  return value;
}

function levelArg(value) {
  const m = /^\s*(?:HSK\s*)?([1-6])\s*$/i.exec(String(value));
  if (!m) throw new HttpsError("invalid-argument", "level is HSK 1 to HSK 6.");
  return `HSK ${m[1]}`;
}

function nameArg(value) {
  const name = String(value || "").trim();
  if (name.length > 60) throw new HttpsError("invalid-argument", "A name has at most 60 characters.");
  return name;
}

/** The admin's own preview accounts, oldest first. */
async function accountsOf(adminUid) {
  const snap = await db.collection(USERS).where("previewOwner", "==", adminUid).get();
  return snap.docs.map((d) => ({id: d.id, ...(d.data() || {})}))
      .filter((a) => isPreviewRole(a.role))
      .sort((a, b) => millisOf(a.createdAt) - millisOf(b.createdAt) || (a.id < b.id ? -1 : 1));
}

const notYours = () => new HttpsError("permission-denied", "This is not your preview account.",
    {reason: "not-yours"});

/** The caller's own preview account; the same answer for any other id. */
function assertOwned(snap, adminUid) {
  const account = snap.exists ? snap.data() || {} : {};
  if (!isPreviewRole(account.role) || account.previewOwner !== adminUid) {
    throw notYours();
  }
  return account;
}

const signInFailed = (id, err) => {
  logger.error(`startPreview ${id}: ${err && err.code}`);
  return new HttpsError("unavailable", "The preview could not be opened. Try again.",
      {reason: "preview-sign-in"});
};

/**
 * A second look before a password is set and handed out: the sign-in itself
 * must be a preview one, whatever the profile says (review 2026-12-22).
 */
async function assertPreviewSignIn(id) {
  const {email} = await getAuth().getUser(id).catch((err) => {
    throw signInFailed(id, err);
  });
  if (!String(email || "").endsWith(EMAIL_DOMAIN)) throw notYours();
}

async function createAccount(caller, {kind, name, nameChinese, level}) {
  if ((await accountsOf(caller.uid)).length >= MAX_ACCOUNTS) {
    throw new HttpsError("failed-precondition",
        `You have ${MAX_ACCOUNTS} preview accounts. Remove one first.`, {reason: "preview-limit"});
  }
  const latin = name || NAMES[kind];
  const email = `preview-${crypto.randomBytes(8).toString("hex")}${EMAIL_DOMAIN}`;
  const {uid} = await getAuth().createUser({email, password: randomPassword(), displayName: latin});
  const profile = {
    role: `preview_${kind}`,
    previewOwner: caller.uid,
    name: latin,
    nameIndonesian: latin,
    ...(nameChinese ? {nameChinese} : {}),
    email,
    ...(kind === "student" ? {level, termSize: 8} : {}),
    active: true,
    previewOf: "",
    previewUntil: Timestamp.now(), // closed until startPreview
    previewSession: "",
    createdAt: FieldValue.serverTimestamp(),
  };
  try {
    // With the search fields at once, so no list shows it for a moment.
    await db.collection(USERS).doc(uid).create({...profile, ...userSearch.searchFieldsOf(profile)});
  } catch (err) {
    await getAuth().deleteUser(uid)
        .catch((e) => logger.error(`createPreviewAccount ${uid}: ${e && e.code}`));
    throw err;
  }
  await writeAudit({action: "preview.create", actorId: caller.uid,
    actorName: latinName(caller.profile), targetType: "users", targetId: uid, detail: kind});
  return {id: uid, ...profile};
}

/** Adds a sample student, teacher or parent of the calling admin. */
exports.createPreviewAccount = onCall(async (request) => {
  const caller = await requireAdmin(request);
  const data = request.data || {};
  const {id} = await createAccount(caller, {
    kind: kindArg(data.kind),
    name: nameArg(data.name),
    nameChinese: nameArg(data.nameChinese),
    level: levelArg(data.level || "HSK 1"),
  });
  return {id};
});

/** The kind of a real person that may be viewed, or an error. */
async function viewedKind(viewUid) {
  const snap = await db.collection(USERS).doc(viewUid).get();
  const kind = previewableRole(snap.exists ? snap.data() : null);
  if (!kind) {
    throw new HttpsError("failed-precondition",
        "Only an active, approved student, an active teacher or an active parent can be viewed.",
        {reason: "cannot-view"});
  }
  return kind;
}

/**
 * Opens a preview: `{id}` one of the admin's accounts, or `{viewUid}` a real
 * person (then the admin's first account of that kind stands for them, made
 * when there is none). For a sample parent, `childLevels` ({account id: level})
 * are the levels picked on the cards of the admin's own sample students.
 * Returns the sign-in of that account.
 */
exports.startPreview = onCall(async (request) => {
  const caller = await requireAdmin(request);
  const data = request.data || {};
  const viewUid = data.viewUid ? docIdArg(data.viewUid, "viewUid") : "";
  const wanted = viewUid ? await viewedKind(viewUid) : data.id ? "" : kindArg(data.kind);
  const level = data.level ? levelArg(data.level) : "";

  let account;
  if (data.id) {
    const id = docIdArg(data.id, "id");
    account = {id, ...assertOwned(await db.collection(USERS).doc(id).get(), caller.uid)};
    if (wanted && account.role !== `preview_${wanted}`) {
      throw new HttpsError("invalid-argument", "This preview account is of the other kind.");
    }
  } else {
    account = (await accountsOf(caller.uid)).find((a) => a.role === `preview_${wanted}`) ||
      await createAccount(caller, {kind: wanted, level: level || "HSK 1"});
  }
  await assertPreviewSignIn(account.id);
  const kind = kindArg(account.role.slice("preview_".length));
  // A sample parent's children are the admin's own sample students, as they
  // are now (owner 2026-12-23): never a real child.
  const studentIds = kind === "parent" && !viewUid ?
    (await accountsOf(caller.uid)).filter((a) => a.role === "preview_student").map((a) => a.id) : null;

  if (viewUid) {
    // Before the account stands for the person or gets a password: who looked
    // at whom, no more. No entry, no preview.
    try {
      await requireAudit({action: "preview.view", actorId: caller.uid,
        actorName: latinName(caller.profile), targetType: "users", targetId: viewUid, detail: kind});
    } catch (err) {
      logger.error("startPreview: no audit entry", err);
      throw new HttpsError("unavailable", "The preview could not be opened. Try again.",
          {reason: "preview-audit"});
    }
  }
  // Any id that is not one of these children is ignored.
  const childLevels = Object.entries(data.childLevels || {})
      .filter(([id]) => studentIds && studentIds.includes(id));
  await Promise.all(childLevels.map(([id, value]) =>
    db.collection(USERS).doc(id).update({level: levelArg(value)})));
  const ref = db.collection(USERS).doc(account.id);
  const session = crypto.randomBytes(12).toString("hex");
  const expiresAtMs = Date.now() + OPEN_MS;
  const password = randomPassword();
  await ref.update({
    previewOf: viewUid,
    previewUntil: Timestamp.fromMillis(expiresAtMs),
    previewSession: session,
    ...(level && kind === "student" && !viewUid ? {level} : {}),
    ...(studentIds ? {studentIds} : {}),
  });
  try {
    await getAuth().updateUser(account.id, {password});
  } catch (err) {
    // Nobody can sign in to it: close it again.
    await ref.update({previewOf: "", previewUntil: Timestamp.now()});
    throw signInFailed(account.id, err);
  }
  return {id: account.id, email: account.email, password, session, expiresAtMs, kind, viewUid};
});

/**
 * Closes the preview that [session] opened. A tab with an older session
 * changes nothing: the account may be open again somewhere else.
 */
exports.stopPreview = onCall(async (request) => {
  const {uid} = await requireAdmin(request);
  const data = request.data || {};
  const id = docIdArg(data.id, "id");
  const session = String(data.session || "");
  const ref = db.collection(USERS).doc(id);
  const mine = (account) => !!session && account.previewSession === session;
  const stopped = await db.runTransaction(async (tx) => {
    if (!mine(assertOwned(await tx.get(ref), uid))) return false;
    tx.update(ref, {previewOf: "", previewUntil: Timestamp.now()});
    return true;
  });
  // Opened again in this very moment: leave the new password alone.
  if (!stopped || !mine((await ref.get()).data() || {})) return {stopped};
  await getAuth().updateUser(id, {password: randomPassword()});
  await getAuth().revokeRefreshTokens(id);
  return {stopped};
});

/** Removes one of the admin's preview accounts with its Quiz progress. */
exports.removePreviewAccount = onCall(async (request) => {
  const {uid} = await requireAdmin(request);
  const id = docIdArg((request.data || {}).id, "id");
  assertOwned(await db.collection(USERS).doc(id).get(), uid);
  await deletePreviewAccount(id, uid);
  return {removed: true};
});
