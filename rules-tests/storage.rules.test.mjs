// Storage rules tests (Build 1B): question-bank media limits. Runs against
// the Storage and Firestore emulators (the rules read the user's role):
//   npm --prefix rules-tests run test:emulator      (from the repo root)
import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, it } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import { doc, setDoc } from "firebase/firestore";
import { deleteObject, getBytes, getDownloadURL, listAll, ref, uploadBytes } from "firebase/storage";

const PROJECT_ID = "demo-chinese-tracker";
let env;

const USERS = {
  admin1: { role: "admin", email: "admin@test", name: "Admin", active: true },
  student1: { role: "student", email: "s1@test", name: "Murid", active: true },
  student2: { role: "student", email: "s2@test", name: "Murid Dua", active: true },
  parent1: { role: "parent", email: "o1@test", name: "Orang Tua", active: true, studentIds: ["student1"] },
  parent2: { role: "parent", email: "o2@test", name: "Orang Tua Lain", active: true, studentIds: ["student2"] },
  teacher1: { role: "teacher", email: "t1@test", name: "Guru", active: true },
  teacher9: { role: "teacher", email: "t9@test", name: "Guru Lain", active: true },
  pending1: { role: "student", email: "p1@test", name: "Baru", active: true, status: "pending" },
};

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
    storage: { rules: readFileSync(new URL("../storage.rules", import.meta.url), "utf8") },
  });
});
after(async () => { await env.cleanup(); });

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
  await env.withSecurityRulesDisabled(async (ctx) => {
    for (const [uid, data] of Object.entries(USERS)) {
      await setDoc(doc(ctx.firestore(), "users", uid), data);
    }
  });
});

const MB = 1024 * 1024;
const upload = (uid, name, size, contentType) =>
  uploadBytes(
    ref(env.authenticatedContext(uid).storage(), `question_bank_media/${uid}/${name}`),
    new Uint8Array(size),
    { contentType },
  );

describe("question bank media limits (Build 1B)", () => {
  it("a recording up to 60 MB is allowed for staff", async () => {
    await assertSucceeds(upload("admin1", "paper.mp3", 25 * MB, "audio/mpeg"));
  });

  it("a recording of 60 MB or more is refused", async () => {
    await assertFails(upload("admin1", "too_long.mp3", 60 * MB + 1, "audio/mpeg"));
  });

  it("a picture stays under 10 MB", async () => {
    await assertSucceeds(upload("admin1", "pic.png", 2 * MB, "image/png"));
    await assertFails(upload("admin1", "big.png", 11 * MB, "image/png"));
  });

  it("a large file that is not audio cannot pass as a recording", async () => {
    await assertFails(upload("admin1", "fake.mp3", 20 * MB, "application/octet-stream"));
  });

  it("students cannot upload bank media", async () => {
    await assertFails(upload("student1", "x.mp3", 1 * MB, "audio/mpeg"));
  });
});

// Owner 2026-11-26: the answer-sheet PDF is the key: admins only.
describe("answer sheets (2026-11-26)", () => {
  const put = (who, folder, size, contentType) =>
    uploadBytes(
      ref(env.authenticatedContext(who).storage(), `answer_sheets/${folder}/key.pdf`),
      new Uint8Array(size),
      { contentType },
    );

  it("an admin stores a PDF in their own folder and reads it back", async () => {
    await assertSucceeds(put("admin1", "admin1", 1 * MB, "application/pdf"));
    await assertSucceeds(
      getBytes(ref(env.authenticatedContext("admin1").storage(), "answer_sheets/admin1/key.pdf")));
  });

  it("not a PDF, too large, or another admin's folder is refused", async () => {
    await assertFails(put("admin1", "admin1", 1 * MB, "image/png"));
    await assertFails(put("admin1", "admin1", 25 * MB, "application/pdf"));
    await assertFails(put("admin1", "someone", 1 * MB, "application/pdf"));
  });

  it("teachers and students neither upload nor read it", async () => {
    await assertSucceeds(put("admin1", "admin1", 1 * MB, "application/pdf"));
    await assertFails(put("teacher1", "teacher1", 1 * MB, "application/pdf"));
    await assertFails(put("student1", "student1", 1 * MB, "application/pdf"));
    for (const who of ["teacher1", "student1"]) {
      await assertFails(
        getBytes(ref(env.authenticatedContext(who).storage(), "answer_sheets/admin1/key.pdf")));
    }
  });
});

// Owner 2026-11-26: the photo kept when an invoice is marked paid: admins only.
describe("payment photos (2026-11-26)", () => {
  const put = (who, size, contentType) =>
    uploadBytes(
      ref(env.authenticatedContext(who).storage(), "payment_proofs/inv1/1.jpg"),
      new Uint8Array(size),
      { contentType },
    );

  it("an admin stores a photo and reads it back", async () => {
    await assertSucceeds(put("admin1", 1 * MB, "image/jpeg"));
    await assertSucceeds(
      getBytes(ref(env.authenticatedContext("admin1").storage(), "payment_proofs/inv1/1.jpg")));
  });

  it("not an image, an SVG, or too large is refused", async () => {
    await assertFails(put("admin1", 1 * MB, "application/pdf"));
    await assertFails(put("admin1", 1 * MB, "image/svg+xml"));
    await assertFails(put("admin1", 21 * MB, "image/jpeg"));
  });

  it("teachers and students neither upload nor read it", async () => {
    await assertSucceeds(put("admin1", 1 * MB, "image/jpeg"));
    for (const who of ["teacher1", "student1"]) {
      await assertFails(put(who, 1 * MB, "image/jpeg"));
      await assertFails(
        getBytes(ref(env.authenticatedContext(who).storage(), "payment_proofs/inv1/1.jpg")));
    }
  });
});

// 2026-12-09 (review): own folders for teachers; approved readers only.
describe("own folders and approved readers (2026-12-09)", () => {
  const put = (who, path, contentType = "image/png") =>
    uploadBytes(ref(env.authenticatedContext(who).storage(), path), new Uint8Array(1024), { contentType });
  const read = (who, path) => getBytes(ref(env.authenticatedContext(who).storage(), path));

  it("a teacher writes only their own materials and bank folders; admins any", async () => {
    await assertSucceeds(put("teacher1", "materials/teacher1/a.png"));
    await assertFails(put("teacher9", "materials/teacher1/a.png"));
    await assertSucceeds(put("teacher1", "question_bank_media/teacher1/a.png"));
    await assertFails(put("teacher9", "question_bank_media/teacher1/b.png"));
    await assertSucceeds(put("admin1", "question_bank_media/teacher1/c.png"));
  });

  it("a pending account reads neither photos nor materials; approved users do", async () => {
    await assertSucceeds(put("student1", "profile_photos/student1/avatar.png"));
    await assertSucceeds(put("teacher1", "materials/teacher1/m.png"));
    await assertFails(read("pending1", "profile_photos/student1/avatar.png"));
    await assertFails(read("pending1", "materials/teacher1/m.png"));
    await assertSucceeds(read("teacher1", "profile_photos/student1/avatar.png"));
    await assertSucceeds(read("student1", "materials/teacher1/m.png"));
    await assertSucceeds(put("pending1", "profile_photos/pending1/avatar.png"));
    await assertSucceeds(read("pending1", "profile_photos/pending1/avatar.png"));
  });

  it("a sign-in without a profile reads nothing (2026-12-25)", async () => {
    await assertSucceeds(put("student1", "profile_photos/student1/avatar.png"));
    await assertSucceeds(put("teacher1", "materials/teacher1/m.png"));
    await assertSucceeds(put("teacher1", "question_bank_media/teacher1/q.png"));
    for (const path of ["profile_photos/student1/avatar.png", "materials/teacher1/m.png", "question_bank_media/teacher1/q.png"]) {
      await assertFails(read("noprofile", path));
    }
  });

  it("a photo: its owner, staff and the linked parent, not another student or parent (2026-12-25)", async () => {
    await assertSucceeds(put("student1", "profile_photos/student1/avatar.png"));
    await assertSucceeds(put("teacher1", "profile_photos/teacher1/avatar.png"));
    for (const who of ["student1", "parent1", "teacher1", "teacher9", "admin1"]) {
      await assertSucceeds(read(who, "profile_photos/student1/avatar.png"));
    }
    for (const who of ["student2", "parent2"]) await assertFails(read(who, "profile_photos/student1/avatar.png"));
    await assertFails(read("student1", "profile_photos/teacher1/avatar.png"));
    // Uploading asks for the download address of one's own photo.
    await assertSucceeds(getDownloadURL(ref(env.authenticatedContext("student1").storage(), "profile_photos/student1/avatar.png")));
  });

  it("nobody lists photos or materials; only staff list the bank's files (2026-12-25)", async () => {
    const list = (who, path) => listAll(ref(env.authenticatedContext(who).storage(), path));
    await assertSucceeds(put("student1", "profile_photos/student1/avatar.png"));
    await assertSucceeds(put("teacher1", "question_bank_media/teacher1/q.png"));
    for (const who of ["student1", "student2", "parent1", "teacher9", "noprofile"]) {
      await assertFails(list(who, "profile_photos/student1"));
      await assertFails(list(who, "materials/teacher1"));
    }
    for (const who of ["student1", "parent1", "noprofile"]) await assertFails(list(who, "question_bank_media/teacher1"));
    await assertSucceeds(read("student1", "question_bank_media/teacher1/q.png"));
    await assertSucceeds(list("teacher1", "question_bank_media/teacher1"));
  });
});

// Owner 2026-12-22 (Preview): an admin's preview account reads what the app
// shows while it is open, nothing afterwards, and never stores a file.
describe("preview accounts (2026-12-22)", () => {
  const account = (role, previewUntil, previewOf = "") => ({ role, previewOwner: "admin1", previewOf, name: "Admin",
    email: "p@test", active: true, previewUntil });
  const at = (who, path) => ref(env.authenticatedContext(who).storage(), path);
  const put = (who, path) => uploadBytes(at(who, path), new Uint8Array(1024), { contentType: "image/png" });
  const FILES = ["profile_photos/student1/avatar.png", "materials/teacher1/m.png", "question_bank_media/teacher1/q.png"];
  const OPEN = ["pv_student", "pv_teacher", "pv_parent"];
  const CLOSED = ["pv_old", "pv_never", "pv_old_parent"];

  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const save = (uid, data) => setDoc(doc(ctx.firestore(), "users", uid), data);
      const soon = new Date(Date.now() + 3600000);
      const past = new Date(Date.now() - 1000);
      await save("pv_student", account("preview_student", soon, "student1"));
      await save("pv_teacher", account("preview_teacher", soon));
      await save("pv_parent", account("preview_parent", soon, "parent1"));
      await save("pv_old_parent", account("preview_parent", past, "parent1"));
      await save("pv_old", account("preview_student", past, "student1"));
      await save("pv_sample_s", account("preview_student", soon));
      await save("pv_sample_p", { ...account("preview_parent", soon), studentIds: ["pv_sample_s"] });
      await save("pv_never", account("preview_teacher", null));
      for (const path of [...FILES, ...[...OPEN, ...CLOSED].map((uid) => `profile_photos/${uid}/old.png`)]) {
        await uploadBytes(ref(ctx.storage(), path), new Uint8Array(1024), { contentType: "image/png" });
      }
    });
  });

  it("an open preview reads the app's files; an expired one does not", async () => {
    for (const path of FILES) {
      for (const who of OPEN) await assertSucceeds(getBytes(at(who, path)));
      for (const who of CLOSED) await assertFails(getBytes(at(who, path)));
    }
  });

  it("a preview reads only the photos of the person it stands for (2026-12-25)", async () => {
    await assertSucceeds(put("student2", "profile_photos/student2/avatar.png"));
    await assertSucceeds(put("pending1", "profile_photos/pending1/avatar.png"));
    await env.withSecurityRulesDisabled((ctx) =>
      uploadBytes(ref(ctx.storage(), "profile_photos/pv_sample_s/a.png"), new Uint8Array(1024), { contentType: "image/png" }));
    for (const who of ["pv_student", "pv_parent", "pv_sample_s", "pv_sample_p"]) {
      await assertFails(getBytes(at(who, "profile_photos/student2/avatar.png")));
    }
    for (const who of ["pv_sample_s", "pv_sample_p"]) {
      await assertFails(getBytes(at(who, "profile_photos/student1/avatar.png")));
      await assertSucceeds(getBytes(at(who, "profile_photos/pv_sample_s/a.png")));
    }
    await assertFails(listAll(at("pv_parent", "profile_photos/student1")));
  });

  it("no preview stores or deletes a file, not even its own photo", async () => {
    for (const who of [...OPEN, ...CLOSED]) {
      await assertFails(put(who, `profile_photos/${who}/avatar.png`));
      await assertFails(deleteObject(at(who, `profile_photos/${who}/old.png`)));
      await assertFails(put(who, `materials/${who}/a.png`));
      await assertFails(put(who, `question_bank_media/${who}/a.png`));
    }
    // Everyone else keeps their own photo, and an admin may tidy up.
    await assertSucceeds(put("student1", "profile_photos/student1/avatar.png"));
    await assertSucceeds(deleteObject(at("student1", "profile_photos/student1/avatar.png")));
    await assertSucceeds(deleteObject(at("admin1", "profile_photos/pv_student/old.png")));
  });
});
