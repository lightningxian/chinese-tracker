// Firestore security rules tests. Runs against the Firestore emulator:
//   npm --prefix rules-tests run test:emulator      (from the repo root)
// Each test seeds a small set of users with rules disabled, then checks what
// each role can do. Keep these in sync with firestore.rules.
import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, it } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  query,
  setDoc,
  updateDoc,
  where,
  writeBatch,
  Timestamp,
  serverTimestamp,
} from "firebase/firestore";

const PROJECT_ID = "demo-chinese-tracker";
let env;

const USERS = {
  admin1: { role: "admin", email: "admin@test", name: "Admin", active: true },
  teacher1: { role: "teacher", email: "t1@test", name: "Guru Satu", active: true },
  teacher2: { role: "teacher", email: "t2@test", name: "Guru Nonaktif", active: false },
  teacher3: { role: "teacher", email: "t3@test", name: "Guru Tiga", active: true },
  student1: { role: "student", email: "s1@test", name: "Murid", active: true, teacherId: "teacher1", level: "HSK 1", termSize: 8 },
  student2: { role: "student", email: "s2@test", name: "Murid Dua", active: true, teacherId: "teacher3", level: "HSK 2", termSize: 8 },
  parent1: { role: "parent", email: "p1@test", name: "Orang Tua", active: true, studentIds: ["student1"], teacherIds: ["teacher1"] },
};

const NOTIFICATIONS = {
  n_student_direct: { userId: "student1", forRole: "student", title: "a", body: "", kind: "grading", read: false },
  n_student_bcast: { userId: "", forRole: "student", title: "b", body: "", kind: "session", read: false },
  n_admin_bcast: { userId: "", forRole: "admin", title: "c", body: "", kind: "registration", read: false },
  n_all_bcast: { userId: "", forRole: "all", title: "d", body: "", kind: "session", read: false },
  n_teacher_direct: { userId: "teacher1", forRole: "teacher", title: "e", body: "", kind: "grading", read: false },
};

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
  });
});
after(async () => { await env.cleanup(); });

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const [uid, data] of Object.entries(USERS)) await setDoc(doc(db, "users", uid), data);
    for (const [id, data] of Object.entries(NOTIFICATIONS)) await setDoc(doc(db, "notifications", id), data);
    await setDoc(doc(db, "question_bank", "q1"), { type: "multiple_choice", level: "HSK 1", createdBy: "teacher1" });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();

describe("self-registration", () => {
  it("lets a student create their own profile with a teacher", async () => {
    await assertSucceeds(setDoc(doc(as("newstudent"), "users", "newstudent"), {
      role: "student", email: "n@test", name: "Baru", active: true,
      teacherId: "teacher1", level: "", termSize: 8, status: "pending",
      placementChoice: "hsk1", placementTarget: "", placementResultCode: "",
    }));
  });

  it("lets a parent create their own profile with no children linked", async () => {
    await assertSucceeds(setDoc(doc(as("newparent"), "users", "newparent"), {
      role: "parent", email: "np@test", name: "Ortu", active: true, studentIds: [], teacherIds: [],
    }));
  });

  it("refuses a self-created TEACHER profile", async () => {
    await assertFails(setDoc(doc(as("sneaky"), "users", "sneaky"), {
      role: "teacher", email: "x@test", name: "Sneaky", active: true,
    }));
  });

  it("refuses a self-created ADMIN profile", async () => {
    await assertFails(setDoc(doc(as("sneaky"), "users", "sneaky"), {
      role: "admin", email: "x@test", name: "Sneaky", active: true,
    }));
  });

  it("still lets an admin create a teacher", async () => {
    await assertSucceeds(setDoc(doc(as("admin1"), "users", "newteacher"), {
      role: "teacher", email: "nt@test", name: "Guru Baru", active: true,
    }));
  });
});

// Owner 2026-12-25: a sign-in alone opens nothing. The person reads their own
// (missing) profile and writes it, which is all registration needs.
describe("a sign-in without a profile", () => {
  const CONTENT = ["settings/scheduling", "exercises/e", "lessons/l", "schedules/s", "holidays/h", "announcements/a",
    "materials/m", "quizzes/q", "class_sessions/c", "class_rosters/c", "test_results/none", "exercise_results/none", "student_progress/none"];
  const seed = () => env.withSecurityRulesDisabled(async (ctx) => {
    for (const path of CONTENT.filter((p) => !p.endsWith("/none"))) await setDoc(doc(ctx.firestore(), path), { status: "published", generated: true });
  });
  it("reads no content until the profile exists and is approved", async () => {
    await seed();
    for (const path of CONTENT) {
      await assertFails(getDoc(doc(as("newbie"), path)), path);
      await assertSucceeds(getDoc(doc(as("student1"), path)), path);
    }
    await assertFails(setDoc(doc(as("newbie"), "student_progress", "p"), { studentId: "newbie" }));
    await assertSucceeds(getDoc(doc(as("newbie"), "settings", "landing")));
    await assertSucceeds(getDoc(doc(as("newbie"), "settings", "pricing")));
  });
  it("sign-up still works: own profile read (missing), written, read again", async () => {
    await seed();
    const own = (uid) => doc(as(uid), "users", uid);
    await assertSucceeds(getDoc(own("newbie")));
    await assertSucceeds(setDoc(own("newbie"), { role: "student", email: "n@test", name: "Baru", active: true, level: "",
      termSize: 8, status: "pending", placementChoice: "hsk1", placementTarget: "", placementResultCode: "" }));
    await assertSucceeds(getDoc(own("newbie")));
    await assertFails(getDoc(doc(as("newbie"), "exercises", "e")), "still waiting for the admin");
    await assertSucceeds(getDoc(own("newparent")));
    await assertSucceeds(setDoc(own("newparent"), { role: "parent", email: "np@test", name: "Ortu", active: true }));
    await assertSucceeds(getDoc(doc(as("newparent"), "exercises", "e")));
  });
  it("an account the admin switched off reads no content either", async () => {
    await seed();
    await env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), "users", "student1"), { active: false }));
    await assertFails(getDoc(doc(as("student1"), "exercises", "e")));
    await assertSucceeds(getDoc(doc(as("student1"), "users", "student1")), "how the app learns it is off");
  });
});

describe("deactivated accounts", () => {
  it("active teacher can read the question bank", async () => {
    await assertSucceeds(getDoc(doc(as("teacher1"), "question_bank", "q1")));
  });
  it("deactivated teacher cannot read the question bank", async () => {
    await assertFails(getDoc(doc(as("teacher2"), "question_bank", "q1")));
  });
  it("deactivated teacher cannot create a notification (staff-only write)", async () => {
    await assertFails(setDoc(doc(as("teacher2"), "notifications", "x"), {
      userId: "", forRole: "teacher", title: "t", body: "", kind: "session", read: false,
    }));
  });
  it("student still cannot read the question bank", async () => {
    await assertFails(getDoc(doc(as("student1"), "question_bank", "q1")));
  });
});

describe("settings/pricing", () => {
  it("is readable without signing in (landing page)", async () => {
    await assertSucceeds(getDoc(doc(env.unauthenticatedContext().firestore(), "settings", "pricing")));
  });
  it("admin can write it", async () => {
    await assertSucceeds(setDoc(doc(as("admin1"), "settings", "pricing"), { package8: 2450000, package16: 3950000 }));
  });
  it("teacher and student cannot write it", async () => {
    await assertFails(setDoc(doc(as("teacher1"), "settings", "pricing"), { package8: 1 }));
    await assertFails(setDoc(doc(as("student1"), "settings", "pricing"), { package8: 1 }));
  });
});

describe("settings/landing (owner 2026-12-04)", () => {
  it("is readable without signing in (front page notices)", async () => {
    await assertSucceeds(getDoc(doc(env.unauthenticatedContext().firestore(), "settings", "landing")));
  });
  it("admin can write it", async () => {
    await assertSucceeds(setDoc(doc(as("admin1"), "settings", "landing"), {
      notices: [{ id: "n1", title: "Libur", body: "", tone: "holiday", fromDate: "2026-12-20", toDate: "2027-01-04" }],
      phone: "0823-3383-6362",
    }));
  });
  it("teacher, student and visitors cannot write it", async () => {
    await assertFails(setDoc(doc(as("teacher1"), "settings", "landing"), { phone: "1" }));
    await assertFails(setDoc(doc(as("student1"), "settings", "landing"), { phone: "1" }));
    await assertFails(setDoc(doc(env.unauthenticatedContext().firestore(), "settings", "landing"), { phone: "1" }));
  });
  it("other settings stay closed to visitors", async () => {
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "settings", "scheduling")));
  });
});

describe("invoices", () => {
  const manual = (by) => ({
    invoiceNumber: "ES-INV-1-M1", studentId: "student1", studentName: "S", teacherId: "teacher1",
    item: "package", description: "8 class sessions", packageSize: 8, priceItemId: "package8",
    kind: "sessions", sessions: 8, amount: 2450000, currency: "IDR", status: "pending",
    paymentMethod: "manual", dueDate: "2026-11-30", createdBy: by, createdAt: Timestamp.now(),
  });
  it("staff can record a pending cash/transfer invoice", async () => {
    await assertSucceeds(setDoc(doc(as("teacher1"), "invoices", "inv_m1"), manual("teacher1")));
    await assertSucceeds(setDoc(doc(as("admin1"), "invoices", "inv_m2"), manual("admin1")));
  });
  it("a client can never create a paid or online invoice, nor settle one", async () => {
    await assertFails(setDoc(doc(as("admin1"), "invoices", "inv_m3"), { ...manual("admin1"), status: "paid" }));
    await assertFails(setDoc(doc(as("admin1"), "invoices", "inv_m4"), { ...manual("admin1"), paymentMethod: "midtrans" }));
    await assertFails(updateDoc(doc(as("admin1"), "invoices", "inv_m1"), { status: "paid" }));
  });
  it("students cannot create invoices; only admin deletes a pending one", async () => {
    await assertFails(setDoc(doc(as("student1"), "invoices", "inv_m5"), manual("student1")));
    await assertSucceeds(setDoc(doc(as("teacher1"), "invoices", "inv_m6"), manual("teacher1")));
    await assertFails(deleteDoc(doc(as("teacher1"), "invoices", "inv_m6")));
    await assertSucceeds(deleteDoc(doc(as("admin1"), "invoices", "inv_m6")));
  });
});

describe("exercise levels", () => {
  const lvl = { name: "HSK 1 · Term 1", exerciseIds: ["ex_1"], studentIds: ["student1"] };
  it("teacher and admin can write", async () => {
    await assertSucceeds(setDoc(doc(as("teacher1"), "exercise_levels", "l1"), lvl));
    await assertSucceeds(setDoc(doc(as("admin1"), "exercise_levels", "l2"), lvl));
  });
  it("student cannot read or write", async () => {
    await assertFails(getDoc(doc(as("student1"), "exercise_levels", "l1")));
    await assertFails(setDoc(doc(as("student1"), "exercise_levels", "l3"), lvl));
  });
});

describe("teacher link codes", () => {
  const codeDoc = (uid) => ({ teacherId: uid, expiresAt: Timestamp.fromMillis(Date.now() + 900000), createdAt: Timestamp.now() });
  it("a teacher can mint a code for themselves", async () => {
    await assertSucceeds(setDoc(doc(as("teacher1"), "teacher_link_codes", "ABC123"), codeDoc("teacher1")));
  });
  it("a student cannot mint a code pointing at themselves", async () => {
    await assertFails(setDoc(doc(as("student1"), "teacher_link_codes", "ZZZ999"), codeDoc("student1")));
  });
  it("a deactivated teacher cannot mint a code", async () => {
    await assertFails(setDoc(doc(as("teacher2"), "teacher_link_codes", "OLD000"), codeDoc("teacher2")));
  });
});

describe("notifications queries (must be provable by the rules)", () => {
  const col = (uid) => collection(as(uid), "notifications");

  it("student: own notifications", async () => {
    const snap = await assertSucceeds(getDocs(query(col("student1"), where("userId", "==", "student1"))));
    if (snap.size !== 1) throw new Error(`expected 1, got ${snap.size}`);
  });
  it("student: broadcasts for student + all", async () => {
    const snap = await assertSucceeds(getDocs(query(col("student1"),
      where("userId", "==", ""), where("forRole", "in", ["student", "all"]))));
    if (snap.size !== 2) throw new Error(`expected 2, got ${snap.size}`);
  });
  // Production refuses this (rules are not filters), but the emulator checks
  // list queries against the actual documents, so it passes here. Skipped.
  it.skip("student: the old broad query is refused (production only)", async () => {
    await assertFails(getDocs(col("student1")));
  });
  it("student: cannot query admin broadcasts", async () => {
    await assertFails(getDocs(query(col("student1"), where("userId", "==", ""), where("forRole", "in", ["admin"]))));
  });
  it("admin: broadcasts for admin + all", async () => {
    const snap = await assertSucceeds(getDocs(query(col("admin1"),
      where("userId", "==", ""), where("forRole", "in", ["admin", "all"]))));
    if (snap.size !== 2) throw new Error(`expected 2, got ${snap.size}`);
  });
  it("parent: 'all' broadcasts", async () => {
    const snap = await assertSucceeds(getDocs(query(col("parent1"),
      where("userId", "==", ""), where("forRole", "in", ["all"]))));
    if (snap.size !== 1) throw new Error(`expected 1, got ${snap.size}`);
  });
  it("teacher: own notifications", async () => {
    const snap = await assertSucceeds(getDocs(query(col("teacher1"), where("userId", "==", "teacher1"))));
    if (snap.size !== 1) throw new Error(`expected 1, got ${snap.size}`);
  });
});

describe("exercise results (written by finishExercise only)", () => {
  const seed = async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "exercise_results", "r_own"), { studentId: "student1", exerciseId: "e1", score: 80 });
      await setDoc(doc(db, "exercise_results", "r_other"), { studentId: "student9", exerciseId: "e1", score: 80 });
    });
  };
  it("a student cannot create a result, even for themselves", async () => {
    await assertFails(setDoc(doc(as("student1"), "exercise_results", "r_new"),
      { studentId: "student1", exerciseId: "e1", score: 100 }));
  });
  it("a student cannot change or delete a result", async () => {
    await seed();
    await assertFails(updateDoc(doc(as("student1"), "exercise_results", "r_own"), { score: 100 }));
    await assertFails(deleteDoc(doc(as("student1"), "exercise_results", "r_own")));
  });
  it("staff cannot create a result from the app either", async () => {
    await assertFails(setDoc(doc(as("teacher1"), "exercise_results", "r_t"),
      { studentId: "student1", exerciseId: "e1", score: 100 }));
    await assertFails(setDoc(doc(as("admin1"), "exercise_results", "r_a"),
      { studentId: "student1", exerciseId: "e1", score: 100 }));
  });
  it("a student, their parent and staff read it; another student cannot", async () => {
    await seed();
    await assertSucceeds(getDoc(doc(as("student1"), "exercise_results", "r_own")));
    await assertSucceeds(getDoc(doc(as("parent1"), "exercise_results", "r_own")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "exercise_results", "r_own")));
    await assertFails(getDoc(doc(as("student1"), "exercise_results", "r_other")));
  });
});

describe("teacher packages (2026-11-13)", () => {
  const pkg = (teacherId, extra = {}) => ({
    title: "HSK 1 A", instructions: "", teacherId, order: 0, type: "multiple_choice", level: "HSK 1",
    skillCategory: "reading", isPublished: true, questions: [], bankSheets: ["310001-RDG"],
    bankQuestionIds: [], createdAt: Timestamp.now(), ...extra,
  });
  const seed = () => env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "exercises", "own"), pkg("teacher1"));
    await setDoc(doc(db, "exercises", "other"), pkg("teacherX"));
    await setDoc(doc(db, "exercises", "legacy"), pkg("teacher1", { questions: [{ prompt: "q", options: ["a", "b"], correctIndex: 0 }], bankSheets: [] }));
  });

  it("a teacher creates a package only under their own uid, never an old-format exercise", async () => {
    await assertSucceeds(setDoc(doc(as("teacher1"), "exercises", "p1"), pkg("teacher1")));
    await assertFails(setDoc(doc(as("teacher1"), "exercises", "p2"), pkg("admin1")));
    await assertFails(setDoc(doc(as("teacher1"), "exercises", "p3"), pkg("teacher1", { questions: [{ prompt: "q" }], bankSheets: [] })));
    await assertFails(setDoc(doc(as("teacher1"), "exercises", "p4"), pkg("teacher1", { bankSheets: [], bankQuestionIds: [] })));
    await assertFails(setDoc(doc(as("teacher2"), "exercises", "p5"), pkg("teacher2")));
    await assertFails(setDoc(doc(as("student1"), "exercises", "p6"), pkg("student1")));
    await assertSucceeds(setDoc(doc(as("admin1"), "exercises", "p7"), pkg("teacherX")));
  });
  it("a teacher edits and deletes only their own packages; admins any exercise", async () => {
    await seed();
    await assertSucceeds(updateDoc(doc(as("teacher1"), "exercises", "own"), { title: "Renamed", isPublished: false }));
    await assertFails(updateDoc(doc(as("teacher1"), "exercises", "own"), { teacherId: "teacherX" }));
    await assertFails(updateDoc(doc(as("teacher1"), "exercises", "own"), { questions: [{ prompt: "q" }] }));
    await assertFails(updateDoc(doc(as("teacher1"), "exercises", "other"), { title: "x" }));
    await assertFails(updateDoc(doc(as("teacher1"), "exercises", "legacy"), { title: "x" }));
    await assertFails(deleteDoc(doc(as("teacher1"), "exercises", "other")));
    await assertFails(deleteDoc(doc(as("teacher1"), "exercises", "legacy")));
    await assertFails(deleteDoc(doc(as("student1"), "exercises", "own")));
    await assertSucceeds(deleteDoc(doc(as("teacher1"), "exercises", "own")));
    await assertSucceeds(updateDoc(doc(as("admin1"), "exercises", "other"), { title: "x" }));
    await assertSucceeds(updateDoc(doc(as("admin1"), "exercises", "legacy"), { title: "x" }));
    await assertSucceeds(deleteDoc(doc(as("admin1"), "exercises", "other")));
  });
});

describe("hardening 2026-11-12 (registration, invoices, attendance, quizzes)", () => {
  const seedSession = (id, extra = {}) => env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), "class_sessions", id), {
      teacherId: "teacher1", isOpen: true, isConcluded: false, sessionDate: "2026-11-12",
      sessionTitle: "HSK 1", startMinutes: 600, endMinutes: 690, capacity: 8, ...extra,
    });
  });
  const record = (sessionId, extra = {}) => ({
    sessionId, studentId: "student1", teacherId: "teacher1", sessionDate: "2026-11-12",
    sessionTitle: "HSK 1", startMinutes: 600, endMinutes: 690, attended: true, joinedBy: "student",
    studentName: "Murid", sessionCredited: false, joinedAt: Timestamp.now(), ...extra,
  });
  const manual = {
    invoiceNumber: "ES-INV-2-M1", studentId: "student1", studentName: "S", teacherId: "teacher1",
    item: "package", description: "8 class sessions", packageSize: 8, priceItemId: "package8",
    kind: "sessions", sessions: 8, amount: 2450000, currency: "IDR", status: "pending",
    paymentMethod: "manual", dueDate: "2026-11-30", createdBy: "admin1", createdAt: Timestamp.now(),
  };

  it("a student cannot register under a made-up or deactivated teacher", async () => {
    const base = { role: "student", email: "x@test", name: "X", active: true, level: "", termSize: 8,
      status: "pending", placementChoice: "hsk1", placementTarget: "", placementResultCode: "" };
    await assertFails(setDoc(doc(as("newstudent"), "users", "newstudent"), { ...base, teacherId: "nobody" }));
    await assertFails(setDoc(doc(as("newstudent"), "users", "newstudent"), { ...base, teacherId: "teacher2" }));
    await assertSucceeds(setDoc(doc(as("newstudent"), "users", "newstudent"), { ...base, teacherId: "teacher1" }));
  });
  it("a student sets the child code once and cannot change it afterwards", async () => {
    await assertSucceeds(updateDoc(doc(as("student1"), "users", "student1"), { parentCode: "ABCDEF" }));
    await assertFails(updateDoc(doc(as("student1"), "users", "student1"), { parentCode: "AAAAAA" }));
  });
  it("a manual invoice cannot carry extra fields, inflated sessions or another student's voucher", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "student_class_terms", "t_own"), { studentId: "student1", packageSize: 8, sessionsRemaining: 8, status: "active" });
      await setDoc(doc(db, "student_class_terms", "t_other"), { studentId: "student9", packageSize: 8, sessionsRemaining: 8, status: "active" });
    });
    await assertFails(setDoc(doc(as("admin1"), "invoices", "h1"), { ...manual, midtransOrderId: "ES-INV-real" }));
    await assertFails(setDoc(doc(as("admin1"), "invoices", "h2"), { ...manual, sessions: 999, packageSize: 999 }));
    await assertFails(setDoc(doc(as("admin1"), "invoices", "h3"), { ...manual, classTermId: "t_other" }));
    await assertFails(setDoc(doc(as("admin1"), "invoices", "h4"), { ...manual, classTermId: "t_missing" }));
    await assertSucceeds(setDoc(doc(as("admin1"), "invoices", "h5"), { ...manual, classTermId: "t_own" }));
    await assertSucceeds(setDoc(doc(as("admin1"), "invoices", "h6"), { ...manual, kind: "book", item: "book", sessions: 0, packageSize: 0 }));
  });
  it("a student joins a class only as sessionId_uid, without status or voucher fields", async () => {
    await seedSession("s_open");
    await assertFails(setDoc(doc(as("student1"), "attendance", "s_open_student1"), record("s_open", { attendanceStatus: "izin" })));
    await assertFails(setDoc(doc(as("student1"), "attendance", "s_open_student1"), record("s_open", { classTermId: "t_own" })));
    await assertFails(setDoc(doc(as("student1"), "attendance", "wrong_id"), record("s_open")));
    // Build 6: students book through bookSession; no direct create any more.
    await assertFails(setDoc(doc(as("student1"), "attendance", "s_open_student1"), record("s_open")));
  });
  it("a student can leave an open class but not a concluded one", async () => {
    await seedSession("s_open");
    await seedSession("s_done", { isOpen: false, isConcluded: true });
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "attendance", "s_open_student1"), record("s_open"));
      await setDoc(doc(db, "attendance", "s_done_student1"), record("s_done", { sessionCredited: true, classTermId: "t_own" }));
    });
    // Build 6: students cancel through cancelBooking; no direct delete.
    await assertFails(deleteDoc(doc(as("student1"), "attendance", "s_open_student1")));
    await assertFails(deleteDoc(doc(as("student1"), "attendance", "s_done_student1")));
    await assertSucceeds(deleteDoc(doc(as("teacher1"), "attendance", "s_open_student1")));
  });
  it("exam attempts are readable by the student, parent and staff, never written", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "exercise_attempts", "e1_student1"), { studentId: "student1", exerciseId: "e1", category: "exam" });
    });
    await assertSucceeds(getDoc(doc(as("student1"), "exercise_attempts", "e1_student1")));
    await assertSucceeds(getDoc(doc(as("parent1"), "exercise_attempts", "e1_student1")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "exercise_attempts", "e1_student1")));
    await assertFails(getDoc(doc(as("student9"), "exercise_attempts", "e1_student1")));
    await assertFails(updateDoc(doc(as("student1"), "exercise_attempts", "e1_student1"), { finishedAt: null }));
    await assertFails(setDoc(doc(as("student1"), "exercise_attempts", "e2_student1"), { studentId: "student1", exerciseId: "e2" }));
    await assertFails(getDoc(doc(as("student1"), "rate_limits", "abc")));
  });
  it("exercise answers and mistake rounds are hidden; my mistakes is read by its student and staff (2026-12-22)", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "exercise_answers", "r1"), { studentId: "student1", keys: { q1: { index: 2 } } });
      await setDoc(doc(db, "mistake_sessions", "student1"), { sessionId: "s", questionIds: ["q1"] });
      await setDoc(doc(db, "exercise_mistakes", "student1"), { studentId: "student1", items: {} });
    });
    for (const uid of ["student1", "parent1", "teacher1", "admin1"]) {
      await assertFails(getDoc(doc(as(uid), "exercise_answers", "r1")));
      await assertFails(getDoc(doc(as(uid), "mistake_sessions", "student1")));
      await assertFails(setDoc(doc(as(uid), "exercise_answers", "r2"), { studentId: "student1" }));
      await assertFails(setDoc(doc(as(uid), "mistake_sessions", "student1"), { sessionId: "x" }));
      await assertFails(setDoc(doc(as(uid), "exercise_mistakes", "student1"), { items: {} }));
      await assertFails(deleteDoc(doc(as(uid), "exercise_mistakes", "student1")));
    }
    await assertSucceeds(getDoc(doc(as("student1"), "exercise_mistakes", "student1")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "exercise_mistakes", "student1")));
    await assertSucceeds(getDoc(doc(as("admin1"), "exercise_mistakes", "student1")));
    await assertFails(getDoc(doc(as("student2"), "exercise_mistakes", "student1")));
    // A student without mistakes has no document: an empty read, not an error.
    await assertSucceeds(getDoc(doc(as("student2"), "exercise_mistakes", "student2")));
  });
  it("quiz results cannot be written from the app any more", async () => {
    await assertFails(setDoc(doc(as("student1"), "quiz_results", "q1"), { studentId: "student1", score: 100 }));
  });
});

describe("push tokens 2026-11-13", () => {
  const token = (uid, extra = {}) => ({ uid, platform: "web", updatedAt: Timestamp.now(), ...extra });

  it("a device registers, reads and removes its own user's token only", async () => {
    await assertSucceeds(setDoc(doc(as("student1"), "push_tokens", "tok1"), token("student1")));
    await assertSucceeds(getDoc(doc(as("student1"), "push_tokens", "tok1")));
    await assertSucceeds(updateDoc(doc(as("student1"), "push_tokens", "tok1"), { platform: "android", updatedAt: Timestamp.now() }));
    await assertFails(getDoc(doc(as("teacher1"), "push_tokens", "tok1")));
    await assertFails(getDoc(doc(as("admin1"), "push_tokens", "tok1")));
    await assertFails(setDoc(doc(as("teacher1"), "push_tokens", "tok1"), token("teacher1")));
    await assertFails(deleteDoc(doc(as("teacher1"), "push_tokens", "tok1")));
    await assertSucceeds(deleteDoc(doc(as("student1"), "push_tokens", "tok1")));
  });
  it("a token cannot name another user, an unknown platform or extra fields", async () => {
    await assertFails(setDoc(doc(as("student1"), "push_tokens", "tok2"), token("teacher1")));
    await assertFails(setDoc(doc(as("student1"), "push_tokens", "tok3"), token("student1", { platform: "ios" })));
    await assertFails(setDoc(doc(as("student1"), "push_tokens", "tok4"), token("student1", { role: "admin" })));
  });
});

describe("supervised tests (Build 1, 2026-11-16)", () => {
  const FORMAT = { family: "hsk", level: "HSK 3", passMark: 180, provisional: false,
    parts: [{ skill: "listening", questions: 40, minutes: 40, maxScore: 100 }] };
  const CODE = { code: "H31005", family: "hsk", level: "HSK 3", releaseYear: 2021,
    sheetKey: "310001-RDG", format: { parts: FORMAT.parts, passMark: 180 },
    active: true, countsForPromotion: true };
  const seed = async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "test_formats", "hsk-3"), FORMAT);
      await setDoc(doc(db, "test_codes", "H31005"), CODE);
      await setDoc(doc(db, "test_sessions", "ts1"), { codeId: "H31005", token: "ABC234",
        openedBy: "teacher1", status: "open" });
      await setDoc(doc(db, "test_attempts", "H31005_student1"), { codeId: "H31005",
        studentId: "student1", sessionId: "ts1", partIndex: 0, answers: {} });
      await setDoc(doc(db, "test_attempts", "H31005_student9"), { codeId: "H31005",
        studentId: "student9", sessionId: "ts1", partIndex: 1, answers: {} });
      await setDoc(doc(db, "test_results", "H31005_student1"), { codeId: "H31005",
        studentId: "student1", total: 200, passMark: 180, passed: true, valid: true });
      await setDoc(doc(db, "test_results", "H31005_student9"), { codeId: "H31005",
        studentId: "student9", total: 100, passMark: 180, passed: false, valid: true });
    });
  };

  it("only admins write formats; staff read them; students cannot", async () => {
    await seed();
    await assertSucceeds(setDoc(doc(as("admin1"), "test_formats", "hsk-4"), FORMAT));
    await assertSucceeds(updateDoc(doc(as("admin1"), "test_formats", "hsk-3"), { passMark: 170 }));
    await assertFails(setDoc(doc(as("teacher1"), "test_formats", "hsk-5"), FORMAT));
    await assertFails(updateDoc(doc(as("teacher1"), "test_formats", "hsk-3"), { passMark: 1 }));
    await assertSucceeds(getDoc(doc(as("teacher1"), "test_formats", "hsk-3")));
    await assertFails(getDoc(doc(as("student1"), "test_formats", "hsk-3")));
    await assertFails(setDoc(doc(as("student1"), "test_formats", "x"), FORMAT));
  });

  it("only admins write codes; the id is the code; only admins delete codes", async () => {
    await seed();
    await assertSucceeds(setDoc(doc(as("admin1"), "test_codes", "H40001"), { ...CODE, code: "H40001" }));
    await assertFails(setDoc(doc(as("admin1"), "test_codes", "H40002"), { ...CODE, code: "OTHER" }));
    await assertFails(setDoc(doc(as("admin1"), "test_codes", "H40003"), { ...CODE, code: "H40003", sheetKey: "" }));
    await assertSucceeds(updateDoc(doc(as("admin1"), "test_codes", "H31005"), { active: false }));
    await assertFails(updateDoc(doc(as("admin1"), "test_codes", "H31005"), { sheetKey: "other" }));
    await assertFails(setDoc(doc(as("teacher1"), "test_codes", "T1"), { ...CODE, code: "T1" }));
    await assertFails(updateDoc(doc(as("teacher1"), "test_codes", "H31005"), { active: false }));
    await assertFails(deleteDoc(doc(as("teacher1"), "test_codes", "H31005")));
    // Owner 2026-11-24: the app deletes only an unused code (else hides it).
    await assertSucceeds(deleteDoc(doc(as("admin1"), "test_codes", "H31005")));
  });

  it("PN-04 students cannot read codes (keys and worksheet stay out of reach); staff can", async () => {
    await seed();
    await assertFails(getDoc(doc(as("student1"), "test_codes", "H31005")));
    await assertFails(getDocs(collection(as("student1"), "test_codes")));
    await assertFails(getDoc(doc(as("parent1"), "test_codes", "H31005")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "test_codes", "H31005")));
    await assertSucceeds(getDocs(collection(as("teacher1"), "test_codes")));
  });

  it("sessions: staff read; nobody writes from the app (tokens stay with staff)", async () => {
    await seed();
    await assertSucceeds(getDoc(doc(as("teacher1"), "test_sessions", "ts1")));
    await assertSucceeds(getDoc(doc(as("admin1"), "test_sessions", "ts1")));
    await assertFails(getDoc(doc(as("student1"), "test_sessions", "ts1")));
    await assertFails(getDocs(query(collection(as("student1"), "test_sessions"), where("token", "==", "ABC234"))));
    await assertFails(setDoc(doc(as("teacher1"), "test_sessions", "ts2"), { codeId: "H31005", token: "ZZZ999" }));
    await assertFails(updateDoc(doc(as("admin1"), "test_sessions", "ts1"), { status: "closed" }));
    await assertFails(setDoc(doc(as("student1"), "test_sessions", "ts3"), { codeId: "H31005" }));
  });

  it("TS-02 attempts: a student reads only their own; staff read all; nobody writes (left-page count is server-only)", async () => {
    await seed();
    await assertSucceeds(getDoc(doc(as("student1"), "test_attempts", "H31005_student1")));
    await assertFails(getDoc(doc(as("student1"), "test_attempts", "H31005_student9")));
    await assertSucceeds(getDocs(query(collection(as("student1"), "test_attempts"),
      where("studentId", "==", "student1"))));
    await assertFails(getDocs(collection(as("student1"), "test_attempts")));
    await assertSucceeds(getDocs(query(collection(as("teacher1"), "test_attempts"),
      where("sessionId", "==", "ts1"))));
    await assertFails(updateDoc(doc(as("student1"), "test_attempts", "H31005_student1"), { partIndex: 0 }));
    await assertFails(setDoc(doc(as("student1"), "test_attempts", "H40001_student1"),
      { codeId: "H40001", studentId: "student1" }));
    await assertFails(updateDoc(doc(as("teacher1"), "test_attempts", "H31005_student1"), { leftCount: 0 }));
  });

  it("PN-04 results: own, parent and staff read; another student cannot; nobody writes a score", async () => {
    await seed();
    await assertSucceeds(getDoc(doc(as("student1"), "test_results", "H31005_student1")));
    await assertSucceeds(getDoc(doc(as("parent1"), "test_results", "H31005_student1")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "test_results", "H31005_student9")));
    await assertFails(getDoc(doc(as("student1"), "test_results", "H31005_student9")));
    await assertFails(getDoc(doc(as("parent1"), "test_results", "H31005_student9")));
    await assertSucceeds(getDocs(query(collection(as("student1"), "test_results"),
      where("studentId", "==", "student1"))));
    await assertFails(updateDoc(doc(as("student1"), "test_results", "H31005_student1"), { total: 300 }));
    await assertFails(setDoc(doc(as("student1"), "test_results", "H40001_student1"),
      { studentId: "student1", total: 300, passed: true }));
    await assertFails(updateDoc(doc(as("teacher1"), "test_results", "H31005_student9"), { valid: false }));
    await assertFails(updateDoc(doc(as("admin1"), "test_results", "H31005_student9"), { valid: false }));
  });

  it("a deactivated teacher loses staff reads", async () => {
    await seed();
    await assertFails(getDoc(doc(as("teacher2"), "test_sessions", "ts1")));
    await assertFails(getDoc(doc(as("teacher2"), "test_attempts", "H31005_student1")));
  });
});

describe("marking queue (Build 2A)", () => {
  const item = (teacherIds) => ({
    source: "test", resultId: "H31005_student1", studentId: "student1",
    teacherIds, questionId: "q1", accepted: ["key"], status: "open",
  });
  const seed = async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "marking_items", "m_t1"), item(["teacher1"]));
      await setDoc(doc(db, "marking_items", "m_other"), item(["someone_else"]));
    });
  };

  it("PN-04 students and parents never read the queue (it holds the keys)", async () => {
    await seed();
    await assertFails(getDoc(doc(as("student1"), "marking_items", "m_t1")));
    await assertFails(getDoc(doc(as("parent1"), "marking_items", "m_t1")));
    await assertFails(getDocs(query(collection(as("student1"), "marking_items"),
      where("studentId", "==", "student1"))));
  });

  it("owner 2026-12-15: every teacher and admin reads the whole queue", async () => {
    await seed();
    await assertSucceeds(getDoc(doc(as("teacher1"), "marking_items", "m_t1")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "marking_items", "m_other")));
    await assertSucceeds(getDoc(doc(as("teacher3"), "marking_items", "m_t1")));
    await assertSucceeds(getDocs(query(collection(as("teacher1"), "marking_items"),
      where("status", "==", "open"))));
    await assertSucceeds(getDoc(doc(as("admin1"), "marking_items", "m_other")));
  });


  it("nobody writes a mark from the app (markAnswer does)", async () => {
    await seed();
    await assertFails(updateDoc(doc(as("teacher1"), "marking_items", "m_t1"),
      { status: "marked", mark: 1 }));
    await assertFails(updateDoc(doc(as("admin1"), "marking_items", "m_t1"),
      { status: "marked", mark: 1 }));
    await assertFails(setDoc(doc(as("student1"), "marking_items", "m_new"), item(["teacher1"])));
  });
});

describe("leaderboard, promotion, level, teacher bank (Build 2B)", () => {
  const entry = { name: "陈美琳", total: 250, max: 300, passed: true };
  const seedBoard = async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "test_results", "H3A_student1"), { codeId: "H3A", studentId: "student1", total: 250 });
      await setDoc(doc(db, "leaderboards", "H3A"), { codeId: "H3A" });
      await setDoc(doc(db, "leaderboards", "H3A", "entries", "student1"), entry);
      await setDoc(doc(db, "leaderboards", "H3B"), { codeId: "H3B" });
      await setDoc(doc(db, "leaderboards", "H3B", "entries", "student2"), entry);
      await setDoc(doc(db, "level_promotions", "student1_1"),
        { studentId: "student1", status: "waiting", fromKey: "1", toKey: "2" });
      await setDoc(doc(db, "users", "student1", "level_history", "h1"), { from: "HSK 1", to: "HSK 2" });
      await setDoc(doc(db, "promotion_progress", "student1"), { count: 2, minCodes: 3 });
    });
  };

  it("LB-01 a student reads the board of a code they sat, not of another code", async () => {
    await seedBoard();
    await assertSucceeds(getDocs(collection(as("student1"), "leaderboards", "H3A", "entries")));
    await assertSucceeds(getDoc(doc(as("student1"), "leaderboards", "H3A")));
    await assertFails(getDocs(collection(as("student1"), "leaderboards", "H3B", "entries")));
    await assertFails(getDocs(collection(as("student2"), "leaderboards", "H3A", "entries")));
    await assertSucceeds(getDocs(collection(as("teacher1"), "leaderboards", "H3B", "entries")));
    await assertSucceeds(getDocs(collection(as("admin1"), "leaderboards", "H3A", "entries")));
    // A student still cannot read another student's result.
    await assertFails(getDoc(doc(as("student2"), "test_results", "H3A_student1")));
  });

  it("nobody writes a board, a recommendation or the level history from the app", async () => {
    await seedBoard();
    await assertFails(setDoc(doc(as("student1"), "leaderboards", "H3A", "entries", "student1"), entry));
    await assertFails(setDoc(doc(as("admin1"), "leaderboards", "H3A", "entries", "x"), entry));
    await assertFails(updateDoc(doc(as("admin1"), "level_promotions", "student1_1"), { status: "approved" }));
    await assertFails(setDoc(doc(as("student1"), "users", "student1", "level_history", "h2"), { to: "HSK 6" }));
  });

  it("a recommendation and the level history: own and staff only", async () => {
    await seedBoard();
    await assertSucceeds(getDoc(doc(as("student1"), "level_promotions", "student1_1")));
    await assertFails(getDoc(doc(as("student2"), "level_promotions", "student1_1")));
    await assertSucceeds(getDoc(doc(as("admin1"), "level_promotions", "student1_1")));
    // The admin's reason is in it: staff only (review 2026-12-26).
    await assertSucceeds(getDocs(collection(as("teacher1"), "users", "student1", "level_history")));
    await assertFails(getDocs(collection(as("student1"), "users", "student1", "level_history")));
    await assertFails(getDocs(collection(as("parent1"), "users", "student1", "level_history")));
    await assertFails(getDocs(collection(as("student2"), "users", "student1", "level_history")));
    await assertSucceeds(getDoc(doc(as("student1"), "promotion_progress", "student1")));
    await assertSucceeds(getDoc(doc(as("parent1"), "promotion_progress", "student1")));
    await assertFails(getDoc(doc(as("student2"), "promotion_progress", "student1")));
    await assertFails(setDoc(doc(as("student1"), "promotion_progress", "student1"), { count: 3 }));
  });

  it("Quiz: the path is read by its student, staff and parent; nobody writes it; the seed stays hidden", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "quiz_progress", "student1"), { hsk1: { unlocked: 3, best: { 1: 80 } } });
      await setDoc(doc(db, "quiz_attempts", "student1"), { hsk: 1, levelNo: 3, seed: "abc" });
    });
    await assertSucceeds(getDoc(doc(as("student1"), "quiz_progress", "student1")));
    await assertSucceeds(getDoc(doc(as("parent1"), "quiz_progress", "student1")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "quiz_progress", "student1")));
    await assertFails(getDoc(doc(as("student2"), "quiz_progress", "student1")));
    await assertFails(setDoc(doc(as("student1"), "quiz_progress", "student1"), { hsk1: { unlocked: 99 } }));
    await assertFails(setDoc(doc(as("admin1"), "quiz_progress", "student1"), { hsk1: { unlocked: 99 } }));
    await assertFails(getDoc(doc(as("student1"), "quiz_attempts", "student1")));
    await assertFails(setDoc(doc(as("student1"), "quiz_attempts", "student1"), { seed: "x" }));
  });

  it("Quiz words (2026-12-21): only the functions read and write the edited lists", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "quiz_words", "hsk1"), { words: [{ s: "爱", p: "ài" }], version: 1 });
    });
    await assertFails(getDoc(doc(as("student1"), "quiz_words", "hsk1")));
    await assertFails(getDoc(doc(as("admin1"), "quiz_words", "hsk1")));
    await assertFails(setDoc(doc(as("admin1"), "quiz_words", "hsk1"), { words: [] }));
  });

  it("the level is the admin's: a student cannot change their own", async () => {
    await assertFails(updateDoc(doc(as("student1"), "users", "student1"), { level: "HSK 6" }));
    await assertSucceeds(updateDoc(doc(as("student1"), "users", "student1"), { phone: "0812" }));
    // Review 2026-12-26: not even the admin, straight from the app (no history).
    await assertFails(updateDoc(doc(as("admin1"), "users", "student1"), { level: "HSK 2" }));
    await assertSucceeds(updateDoc(doc(as("admin1"), "users", "student1"), { parentName: "Ibu Sari" }));
  });

  it("a teacher writes only their own bank questions", async () => {
    const q = { type: "multiple_choice", level: "HSK 1" };
    await assertSucceeds(setDoc(doc(as("teacher3"), "question_bank", "t3q"), { ...q, createdBy: "teacher3" }));
    await assertFails(setDoc(doc(as("teacher3"), "question_bank", "t3x"), { ...q, createdBy: "teacher1" }));
    await assertFails(setDoc(doc(as("teacher3"), "question_bank", "t3y"), q));
    // q1 belongs to teacher1.
    await assertSucceeds(updateDoc(doc(as("teacher1"), "question_bank", "q1"), { level: "HSK 2" }));
    await assertFails(updateDoc(doc(as("teacher3"), "question_bank", "q1"), { level: "HSK 3" }));
    await assertFails(updateDoc(doc(as("teacher1"), "question_bank", "q1"), { createdBy: "teacher3" }));
    await assertSucceeds(updateDoc(doc(as("teacher3"), "question_bank", "q1"), { usageCount: 1 }));
    await assertFails(deleteDoc(doc(as("teacher3"), "question_bank", "q1")));
    await assertSucceeds(deleteDoc(doc(as("teacher1"), "question_bank", "q1")));
    await assertSucceeds(setDoc(doc(as("admin1"), "question_bank", "a1"), { ...q, createdBy: "someone" }));
    await assertFails(setDoc(doc(as("student1"), "question_bank", "s1"), { ...q, createdBy: "student1" }));
  });
});

// Build 3: pending registrations, placement results, rooms, teacher levels.
describe("registration approval and placement (Build 3)", () => {
  const pendingBase = {
    role: "student", email: "w@test", name: "Menunggu", active: true, status: "pending",
    teacherId: "", level: "", termSize: 8, placementChoice: "test",
    placementTarget: "HSK 4", placementResultCode: "",
  };
  const seedPending = async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "users", "pending1"), pendingBase);
      await setDoc(doc(db, "users", "rejected1"), { ...pendingBase, status: "rejected", rejectReason: "x" });
      await setDoc(doc(db, "exercises", "e1"), { title: "E", bankSheets: ["s"] });
      await setDoc(doc(db, "class_sessions", "c1"), { teacherId: "teacher1", isOpen: true });
      await setDoc(doc(db, "test_results", "C_pending1"), { studentId: "pending1", total: 1 });
      await setDoc(doc(db, "test_attempts", "sess_visitor"), { studentId: "", visitor: true, keyHash: "h" });
      await setDoc(doc(db, "placement_results", "sess_visitor"), { name: "V", whatsapp: "0812", resultCode: "ABCDEF" });
      await setDoc(doc(db, "placement_contacts", "sess_visitor"), { whatsapp: "0812" });
      await setDoc(doc(db, "notifications", "n_pending"), { userId: "pending1", forRole: "student", title: "w", body: "", kind: "registration", read: false });
    });
  };

  it("a student registers as pending with no level and no teacher", async () => {
    await assertSucceeds(setDoc(doc(as("newstudent"), "users", "newstudent"), pendingBase));
  });
  it("a student cannot register approved, with a level, or with teacher levels", async () => {
    const write = (extra) => setDoc(doc(as("newstudent"), "users", "newstudent"), { ...pendingBase, ...extra });
    await assertFails(write({ status: "active" }));
    const { status, ...noStatus } = pendingBase;
    await assertFails(setDoc(doc(as("newstudent"), "users", "newstudent"), noStatus));
    await assertFails(write({ level: "HSK 4" }));
    await assertFails(write({ levels: ["HSK 1"] }));
    await assertFails(write({ placementChoice: "skip" }));
    await assertFails(write({ approvedBy: "admin1" }));
  });
  it("a pending student reads only their own profile and their notices", async () => {
    await seedPending();
    await assertSucceeds(getDoc(doc(as("pending1"), "users", "pending1")));
    await assertSucceeds(getDoc(doc(as("pending1"), "notifications", "n_pending")));
    await assertFails(getDoc(doc(as("pending1"), "exercises", "e1")));
    await assertFails(getDoc(doc(as("pending1"), "class_sessions", "c1")));
    await assertFails(getDoc(doc(as("pending1"), "test_results", "C_pending1")));
    await assertFails(getDoc(doc(as("pending1"), "users", "teacher1")));
    await assertFails(getDoc(doc(as("pending1"), "settings", "rooms")));
    await assertFails(getDoc(doc(as("rejected1"), "exercises", "e1")));
    // An approved student (no status field) still reads them.
    await assertSucceeds(getDoc(doc(as("student1"), "exercises", "e1")));
  });
  it("a student cannot approve themselves or change their choice, level, levels or teacher", async () => {
    await seedPending();
    const self = (data) => updateDoc(doc(as("pending1"), "users", "pending1"), data);
    await assertFails(self({ status: "active" }));
    await assertFails(self({ level: "HSK 4" }));
    await assertFails(self({ levels: ["HSK 4"] }));
    await assertFails(self({ teacherId: "teacher1" }));
    await assertFails(self({ placementTarget: "HSK 6" }));
    await assertFails(self({ placementResultCode: "ZZZZZZ" }));
    await assertSucceeds(self({ whatsapp: "0812" }));
    await assertFails(updateDoc(doc(as("student1"), "users", "student1"), { status: "pending" }));
    await assertFails(updateDoc(doc(as("teacher1"), "users", "teacher1"), { levels: ["HSK 1"] }));
    await assertSucceeds(updateDoc(doc(as("admin1"), "users", "teacher1"), { levels: ["HSK 1", "HSK 2"] }));
  });
  it("placement results: admins only (2026-12-25); visitor attempts: staff; no client writes", async () => {
    await seedPending();
    await assertFails(getDoc(doc(as("teacher1"), "placement_results", "sess_visitor")));
    await assertSucceeds(getDoc(doc(as("admin1"), "placement_results", "sess_visitor")));
    await assertFails(getDoc(doc(as("student1"), "placement_results", "sess_visitor")));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "placement_results", "sess_visitor")));
    await assertFails(setDoc(doc(as("admin1"), "placement_results", "x"), { resultCode: "AAAAAA" }));
    await assertSucceeds(getDoc(doc(as("teacher1"), "test_attempts", "sess_visitor")));
    await assertFails(getDoc(doc(as("student1"), "test_attempts", "sess_visitor")));
  });
  it("a visitor's WhatsApp number (placement_contacts): admins only, no client writes", async () => {
    await seedPending();
    const path = ["placement_contacts", "sess_visitor"];
    await assertSucceeds(getDoc(doc(as("admin1"), ...path)));
    await assertSucceeds(getDocs(collection(as("admin1"), "placement_contacts")));
    for (const uid of ["teacher1", "student1", "parent1", "pending1"]) {
      await assertFails(getDoc(doc(as(uid), ...path)));
      await assertFails(getDocs(collection(as(uid), "placement_contacts")));
    }
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), ...path)));
    for (const uid of ["admin1", "teacher1", "student1"]) {
      await assertFails(updateDoc(doc(as(uid), ...path), { whatsapp: "1" }));
      await assertFails(deleteDoc(doc(as(uid), ...path)));
      await assertFails(setDoc(doc(as(uid), "placement_contacts", "x"), { whatsapp: "1" }));
    }
  });
  it("settings/rooms: everyone signed in reads, only the admin writes", async () => {
    await assertSucceeds(setDoc(doc(as("admin1"), "settings", "rooms"), { names: ["Main", "Sub Room"] }));
    await assertSucceeds(getDoc(doc(as("teacher1"), "settings", "rooms")));
    await assertSucceeds(getDoc(doc(as("student1"), "settings", "rooms")));
    await assertFails(setDoc(doc(as("teacher1"), "settings", "rooms"), { names: ["Room 9"] }));
  });
});

// Build 9 part 2: the worksheet index of the question bank.
describe("bank sheets index (Build 9 part 2)", () => {
  it("staff read it; students and parents do not; nobody writes it", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "bank_sheets", "s_310901-KK"), { key: "310901-KK", count: 11 });
    });
    await assertSucceeds(getDoc(doc(as("teacher1"), "bank_sheets", "s_310901-KK")));
    await assertSucceeds(getDoc(doc(as("admin1"), "bank_sheets", "s_310901-KK")));
    await assertFails(getDoc(doc(as("student1"), "bank_sheets", "s_310901-KK")));
    await assertFails(getDoc(doc(as("parent1"), "bank_sheets", "s_310901-KK")));
    await assertFails(setDoc(doc(as("admin1"), "bank_sheets", "x"), { key: "x" }));
  });
});

// Build 4: the progress summary and teachers' follow-up notes.
describe("progress summary and notes (Build 4)", () => {
  const seed = async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "progress_summary", "student1"), { status: "good", warnings: [] });
      await setDoc(doc(db, "progress_summary", "student2"), { status: "attention", warnings: [] });
      await setDoc(doc(db, "progress_notes", "n1"), { studentId: "student1", teacherId: "teacher1", teacherName: "Guru Satu", text: "Bagus" });
    });
  };
  const note = (extra = {}) => ({ studentId: "student1", teacherId: "teacher1", teacherName: "Guru Satu", text: "Rajin", ...extra });

  it("the student, staff and the linked parent read a summary; nobody writes it", async () => {
    await seed();
    await assertSucceeds(getDoc(doc(as("student1"), "progress_summary", "student1")));
    await assertFails(getDoc(doc(as("student1"), "progress_summary", "student2")));
    await assertSucceeds(getDoc(doc(as("parent1"), "progress_summary", "student1")));
    await assertFails(getDoc(doc(as("parent1"), "progress_summary", "student2")));
    await assertSucceeds(getDoc(doc(as("teacher3"), "progress_summary", "student1")));
    await assertSucceeds(getDoc(doc(as("admin1"), "progress_summary", "student2")));
    await assertFails(setDoc(doc(as("admin1"), "progress_summary", "student1"), { status: "good" }));
    await assertFails(setDoc(doc(as("student1"), "progress_summary", "student1"), { status: "good" }));
  });
  it("owner 2026-12-15: any teacher adds notes; a student never", async () => {
    await assertSucceeds(setDoc(doc(as("teacher1"), "progress_notes", "a"), note()));
    await assertSucceeds(setDoc(doc(as("teacher3"), "progress_notes", "b"), note({ teacherId: "teacher3", teacherName: "Guru Tiga" })));
    await assertFails(setDoc(doc(as("teacher1"), "progress_notes", "c"), note({ teacherId: "teacher3" })));
    await assertFails(setDoc(doc(as("teacher1"), "progress_notes", "d"), note({ text: "x".repeat(501) })));
    await assertFails(setDoc(doc(as("student1"), "progress_notes", "e"), note({ teacherId: "student1" })));
    await assertSucceeds(setDoc(doc(as("admin1"), "progress_notes", "f"), note({ teacherId: "admin1", teacherName: "Admin", studentId: "student2" })));
  });
  it("owner 2026-12-25: a note is signed with the writer's own name, and the name stays", async () => {
    await seed();
    await assertFails(setDoc(doc(as("teacher1"), "progress_notes", "g"), note({ teacherName: "Guru Tiga" })));
    await assertFails(setDoc(doc(as("teacher1"), "progress_notes", "h"), note({ teacherName: "" })));
    await assertFails(updateDoc(doc(as("teacher1"), "progress_notes", "n1"), { teacherName: "Kepala Sekolah" }));
    // As in the app: the Indonesian name first, without spaces around it.
    await env.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), "users", "teacher1"), { nameIndonesian: " Guru Baru " });
    });
    await assertSucceeds(setDoc(doc(as("teacher1"), "progress_notes", "i"), note({ teacherName: "Guru Baru" })));
    await assertFails(setDoc(doc(as("teacher1"), "progress_notes", "j"), note()));
    // An older note keeps its signature when an admin or the author edits it.
    await assertSucceeds(updateDoc(doc(as("admin1"), "progress_notes", "n1"), { text: "Diperbaiki" }));
    await assertSucceeds(updateDoc(doc(as("teacher1"), "progress_notes", "n1"), { text: "Lebih baik" }));
  });
  it("notes: the student and the parent read; the author or an admin edits; another teacher cannot", async () => {
    await seed();
    await assertSucceeds(getDoc(doc(as("student1"), "progress_notes", "n1")));
    await assertSucceeds(getDoc(doc(as("parent1"), "progress_notes", "n1")));
    await assertFails(getDoc(doc(as("student2"), "progress_notes", "n1")));
    await assertSucceeds(updateDoc(doc(as("teacher1"), "progress_notes", "n1"), { text: "Lebih baik" }));
    await assertFails(updateDoc(doc(as("teacher3"), "progress_notes", "n1"), { text: "Bukan saya" }));
    await assertFails(updateDoc(doc(as("teacher1"), "progress_notes", "n1"), { studentId: "student2" }));
    await assertFails(deleteDoc(doc(as("teacher3"), "progress_notes", "n1")));
    await assertSucceeds(deleteDoc(doc(as("admin1"), "progress_notes", "n1")));
  });
});

// Build 5: the voucher ledger; invoices stay closed to client writes.
describe("voucher ledger (Build 5)", () => {
  it("the student, staff and the linked parent read an entry; nobody writes", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "voucher_history", "inv1_purchase"), { kind: "purchase", studentId: "student1", sessions: 8 });
    });
    await assertSucceeds(getDoc(doc(as("student1"), "voucher_history", "inv1_purchase")));
    await assertSucceeds(getDoc(doc(as("parent1"), "voucher_history", "inv1_purchase")));
    await assertSucceeds(getDoc(doc(as("teacher3"), "voucher_history", "inv1_purchase")));
    await assertFails(getDoc(doc(as("student2"), "voucher_history", "inv1_purchase")));
    await assertFails(setDoc(doc(as("admin1"), "voucher_history", "x"), { kind: "purchase", studentId: "student1" }));
    await assertFails(setDoc(doc(as("student1"), "voucher_history", "y"), { kind: "purchase", studentId: "student1" }));
  });
  it("session notes: the class's teacher and admins write, staff read, students never", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "sn1"), { teacherId: "teacher1", coTeacherIds: ["teacher3"], sessionDate: "2026-12-10" });
    });
    const note = (uid, extra = {}) => ({ sessionId: "sn1", note: "Budi came late", updatedBy: uid, updatedByName: "T", updatedAt: serverTimestamp(), ...extra });
    await assertSucceeds(setDoc(doc(as("teacher1"), "session_notes", "sn1"), note("teacher1")));
    await assertSucceeds(setDoc(doc(as("teacher3"), "session_notes", "sn1"), note("teacher3")));
    await assertSucceeds(setDoc(doc(as("admin1"), "session_notes", "sn1"), note("admin1")));
    await assertSucceeds(getDoc(doc(as("teacher3"), "session_notes", "sn1")));
    await assertFails(getDoc(doc(as("student1"), "session_notes", "sn1")));
    await assertFails(getDoc(doc(as("parent1"), "session_notes", "sn1")));
    await assertFails(setDoc(doc(as("student1"), "session_notes", "sn1"), note("student1")));
    // Another teacher's class, another writer's name, extra keys, a long note.
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "sn2"), { teacherId: "teacher3", sessionDate: "2026-12-10" });
    });
    await assertFails(setDoc(doc(as("teacher1"), "session_notes", "sn2"), note("teacher1", { sessionId: "sn2" })));
    await assertFails(setDoc(doc(as("teacher1"), "session_notes", "sn1"), note("teacher3")));
    await assertFails(setDoc(doc(as("teacher1"), "session_notes", "sn1"), note("teacher1", { extra: 1 })));
    await assertFails(setDoc(doc(as("teacher1"), "session_notes", "sn1"), note("teacher1", { note: "x".repeat(1001) })));
    await assertFails(deleteDoc(doc(as("admin1"), "session_notes", "sn1")));
  });
  it("a student cannot create or flip an invoice", async () => {
    await assertFails(setDoc(doc(as("student1"), "invoices", "self"), {
      invoiceNumber: "X", studentId: "student1", amount: 1, status: "pending", paymentMethod: "manual",
      kind: "sessions", sessions: 8, packageSize: 8, createdBy: "student1" }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "invoices", "inv2"), { studentId: "student1", status: "pending", amount: 1 });
    });
    await assertFails(updateDoc(doc(as("student1"), "invoices", "inv2"), { status: "paid" }));
    await assertFails(updateDoc(doc(as("admin1"), "invoices", "inv2"), { status: "paid" }));
  });
});

// Build 6: the timetable is written by functions; days off by the teacher.
describe("timetable (Build 6)", () => {
  it("schedules: approved users read, nobody writes; locks closed", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "schedules", "sc1"), { className: "A", teacherId: "teacher1", weekday: 1 });
      await setDoc(doc(ctx.firestore(), "schedule_locks", "teacher1"), { version: 1 });
    });
    await assertSucceeds(getDoc(doc(as("student1"), "schedules", "sc1")));
    await assertSucceeds(getDoc(doc(as("teacher3"), "schedules", "sc1")));
    await assertFails(setDoc(doc(as("admin1"), "schedules", "sc2"), { className: "B" }));
    await assertFails(getDoc(doc(as("admin1"), "schedule_locks", "teacher1")));
    await assertFails(setDoc(doc(as("admin1"), "schedule_locks", "teacher1"), { version: 9 }));
  });
  it("days off: the teacher writes their own, the admin any; staff read", async () => {
    await assertSucceeds(setDoc(doc(as("teacher1"), "teacher_days_off", "d1"), { teacherId: "teacher1", date: "2026-12-01", reason: "x" }));
    await assertFails(setDoc(doc(as("teacher3"), "teacher_days_off", "d2"), { teacherId: "teacher1", date: "2026-12-01" }));
    await assertSucceeds(setDoc(doc(as("admin1"), "teacher_days_off", "d3"), { teacherId: "teacher3", date: "2026-12-02" }));
    await assertSucceeds(getDoc(doc(as("teacher3"), "teacher_days_off", "d1")));
    await assertFails(getDoc(doc(as("student1"), "teacher_days_off", "d1")));
    await assertFails(deleteDoc(doc(as("teacher3"), "teacher_days_off", "d1")));
    await assertSucceeds(deleteDoc(doc(as("teacher1"), "teacher_days_off", "d1")));
  });
  it("a client cannot set scheduleId on a session; a teacher edits their availability", async () => {
    await assertFails(setDoc(doc(as("teacher1"), "class_sessions", "gen"), { teacherId: "teacher1", scheduleId: "sc1", sessionDate: "2026-12-01" }));
    // Owner 2026-12-25: every class is made by a function (saveClass).
    for (const uid of ["teacher1", "admin1", "student1"]) {
      await assertFails(setDoc(doc(as(uid), "class_sessions", "own"), { teacherId: "teacher1", sessionDate: "2026-12-01" }));
    }
    await assertSucceeds(updateDoc(doc(as("teacher1"), "users", "teacher1"), { availability: { "1": [{ startMinutes: 900, endMinutes: 1200 }] } }));
  });
});

describe("generated sessions (Build 6)", () => {
  it("students and parents read the generated timetable of every teacher", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "sch_x_20270105"), { teacherId: "teacher3", scheduleId: "sch_x", generated: true, sessionDate: "2027-01-05" });
      await setDoc(doc(ctx.firestore(), "class_sessions", "oneoff_t3"), { teacherId: "teacher3", sessionDate: "2027-01-05" });
    });
    await assertSucceeds(getDoc(doc(as("student1"), "class_sessions", "sch_x_20270105")));
    await assertSucceeds(getDoc(doc(as("parent1"), "class_sessions", "sch_x_20270105")));
    await assertFails(getDoc(doc(as("student1"), "class_sessions", "oneoff_t3")), "a one-off they are not on");
    // Owner 2026-12-15: a student reads a one-off class they are on; their
    // parent too (2026-12-25), any of the first five children.
    const kids = ["student2", "student3", "student4", "student5", "student1"];
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "users", "parent_of_5"), { role: "parent", email: "p5@test", name: "Orang Tua Lima", active: true, studentIds: kids, teacherIds: [] });
      await setDoc(doc(ctx.firestore(), "users", "parent_of_0"), { role: "parent", email: "p0@test", name: "Orang Tua Nol", active: true });
    });
    for (const uid of ["parent1", "parent_of_5"]) {
      await assertFails(getDoc(doc(as(uid), "class_sessions", "oneoff_t3")));
    }
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "attendance", "oneoff_t3_student1"), { sessionId: "oneoff_t3", studentId: "student1" });
    });
    for (const uid of ["student1", "parent1", "parent_of_5"]) {
      await assertSucceeds(getDoc(doc(as(uid), "class_sessions", "oneoff_t3")));
    }
    await assertFails(getDoc(doc(as("parent_of_0"), "class_sessions", "oneoff_t3")));
    await assertFails(setDoc(doc(as("teacher3"), "class_sessions", "fake"), { teacherId: "teacher3", generated: true, sessionDate: "2027-01-06" }));
  });
  it("owner 2026-12-15: the admin changes the seats of a timetable class", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "sch_y_20270105"), { teacherId: "teacher3", scheduleId: "sch_y", generated: true, sessionDate: "2027-01-05", status: "ongoing", capacity: 10, bookedCount: 10 });
    });
    await assertSucceeds(updateDoc(doc(as("admin1"), "class_sessions", "sch_y_20270105"), { capacity: 15, capacityOverride: true }));
    await assertFails(updateDoc(doc(as("admin1"), "class_sessions", "sch_y_20270105"), { bookedCount: 3 }), "bookedCount stays the functions'");
    await assertFails(updateDoc(doc(as("student1"), "class_sessions", "sch_y_20270105"), { capacity: 99 }));
    await assertFails(updateDoc(doc(as("teacher3"), "class_sessions", "sch_y_20270105"), { capacity: 99 }), "not its teacher either");
    for (const bad of [0, 201, 9.5, "9"]) {
      await assertFails(updateDoc(doc(as("admin1"), "class_sessions", "sch_y_20270105"), { capacity: bad }), `refuses ${bad}`);
    }
    await env.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), "class_sessions", "sch_y_20270105"), { isConcluded: true });
    });
    await assertFails(updateDoc(doc(as("admin1"), "class_sessions", "sch_y_20270105"), { capacity: 12 }), "closed");
  });
  it("owner 2026-12-25: a teacher cannot add themself to a class or move one", async () => {
    const seat = { teacherId: "teacher1", coTeacherIds: [], sessionDate: "2027-01-05", startMinutes: 600, endMinutes: 690,
      capacity: 8, room: "Main", isOpen: true, isConcluded: false, sessionTitle: "HSK 1" };
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "one"), { ...seat, scheduleId: "", oneOff: true, generated: true });
      await setDoc(doc(ctx.firestore(), "class_sessions", "weekly"), { ...seat, scheduleId: "sch_z", generated: true });
    });
    const changes = [{ coTeacherIds: ["teacher3"] }, { teacherId: "teacher3" }, { sessionDate: "2027-01-06" }, { startMinutes: 660 },
      { endMinutes: 720 }, { room: "Sub Room" }, { sessionTitle: "Lain" }, { isOpen: false }, { capacity: 20 }, { moved: true },
      { oneOff: false }, { generated: false }, { scheduleId: "x" }];
    for (const id of ["one", "weekly"]) {
      for (const change of changes) {
        for (const uid of ["teacher1", "teacher3", "student1", "parent1"]) {
          await assertFails(updateDoc(doc(as(uid), "class_sessions", id), change), `${uid} ${JSON.stringify(change)}`);
        }
        // The admin's own door is the seats; the rest goes through the functions.
        if (!("capacity" in change)) await assertFails(updateDoc(doc(as("admin1"), "class_sessions", id), change));
      }
    }
  });
  it("owner 2026-12-25: a one-off nobody booked is deleted by its own teacher or an admin", async () => {
    const put = (id, extra) => env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), "class_sessions", id),
      { teacherId: "teacher1", coTeacherIds: ["teacher3"], scheduleId: "", oneOff: true, generated: true, bookedCount: 0, ...extra }));
    await put("free", {});
    await put("free2", {});
    await put("booked", { bookedCount: 1 });
    await put("closed", { isConcluded: true });
    await put("weekly", { scheduleId: "sch_z", oneOff: false });
    for (const id of ["booked", "closed", "weekly"]) {
      for (const uid of ["teacher1", "admin1"]) await assertFails(deleteDoc(doc(as(uid), "class_sessions", id)), `${uid} ${id}`);
    }
    for (const uid of ["teacher3", "student1", "parent1"]) await assertFails(deleteDoc(doc(as(uid), "class_sessions", "free")), uid);
    await assertSucceeds(deleteDoc(doc(as("teacher1"), "class_sessions", "free")));
    await assertSucceeds(deleteDoc(doc(as("admin1"), "class_sessions", "free2")));
    // The app's delete: the walk-ins and the class in one batch, all or nothing.
    await put("walkins", {});
    await put("late", {});
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "attendance", "walkins_student1"), { sessionId: "walkins", studentId: "student1", joinedBy: "teacher" });
      await setDoc(doc(ctx.firestore(), "attendance", "late_student1"), { sessionId: "late", studentId: "student1", booked: true });
    });
    const both = (id) => {
      const db = as("teacher1");
      return writeBatch(db).delete(doc(db, "attendance", `${id}_student1`)).delete(doc(db, "class_sessions", id)).commit();
    };
    await assertSucceeds(both("walkins"));
    await assertFails(both("late"), "a booking came in meanwhile");
  });
});

// Build 7: the session's life and the voucher counters are written by
// functions; staff keep only the attendance notes.
describe("teaching day (Build 7)", () => {
  it("session status fields are closed to clients", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "o7"), { teacherId: "teacher1", sessionDate: "2027-01-05", isOpen: true, isConcluded: false });
      await setDoc(doc(ctx.firestore(), "class_sessions", "g7"), { teacherId: "teacher1", scheduleId: "sc", generated: true, sessionDate: "2027-01-05", status: "scheduled" });
    });
    for (const f of [{ status: "done" }, { isConcluded: true }, { checkInAt: 1 }, { lateCheckIn: false }, { teacherId: "teacher3" }, { bookedCount: 0 }]) {
      await assertFails(updateDoc(doc(as("teacher1"), "class_sessions", "o7"), f));
      await assertFails(updateDoc(doc(as("admin1"), "class_sessions", "g7"), f));
    }
    await assertFails(setDoc(doc(as("teacher1"), "class_sessions", "x7"), { teacherId: "teacher1", sessionDate: "2027-01-06", status: "done" }));
    await assertFails(deleteDoc(doc(as("admin1"), "class_sessions", "g7")), "generated: cancel instead");
    await assertSucceeds(deleteDoc(doc(as("teacher1"), "class_sessions", "o7")));
  });
  it("attendance: staff change notes only; a booking is not deleted by hand", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "g7"), { teacherId: "teacher1", scheduleId: "sc" });
      await setDoc(doc(ctx.firestore(), "class_sessions", "o7"), { teacherId: "teacher1" });
      await setDoc(doc(ctx.firestore(), "attendance", "g7_student1"), { sessionId: "g7", studentId: "student1", teacherId: "teacher1", booked: true, classTermId: "t1", sessionCredited: false });
      await setDoc(doc(ctx.firestore(), "attendance", "o7_student2"), { sessionId: "o7", studentId: "student2", teacherId: "teacher1", attended: true, joinedBy: "teacher", sessionCredited: false });
    });
    await assertSucceeds(updateDoc(doc(as("teacher1"), "attendance", "g7_student1"), { notes: "came late" }));
    await assertFails(updateDoc(doc(as("teacher1"), "attendance", "g7_student1"), { attendanceStatus: "hadir" }));
    await assertFails(updateDoc(doc(as("admin1"), "attendance", "g7_student1"), { sessionCredited: true }));
    await assertFails(deleteDoc(doc(as("teacher1"), "attendance", "g7_student1")));
    await assertSucceeds(deleteDoc(doc(as("teacher1"), "attendance", "o7_student2")), "a walk-in before the close");
  });
  it("owner 2026-12-25: only an admin or a teacher of that class writes its attendance", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "class_sessions", "c9"), { teacherId: "teacher1", coTeacherIds: ["teacher3"] });
      await setDoc(doc(db, "class_sessions", "c10"), { teacherId: "teacher3" });
      for (const c of ["c9", "c10"]) {
        // teacherId on the record is a copy: the class itself decides.
        await setDoc(doc(db, "attendance", `${c}_student1`), { sessionId: c, studentId: "student1", teacherId: "teacher1", joinedBy: "teacher", attended: true });
      }
    });
    const note = (uid, c, notes) => updateDoc(doc(as(uid), "attendance", `${c}_student1`), { notes });
    for (const uid of ["teacher1", "teacher3", "admin1"]) await assertSucceeds(note(uid, "c9", `from ${uid}`));
    await assertFails(note("teacher1", "c10", "not my class"));
    await assertFails(updateDoc(doc(as("teacher1"), "attendance", "c10_student1"), { minutesAttended: 60 }));
    await assertFails(deleteDoc(doc(as("teacher1"), "attendance", "c10_student1")));
    await assertSucceeds(note("teacher1", "c9", "x".repeat(1000)));
    for (const bad of ["x".repeat(1001), 5, null, ["a"]]) await assertFails(note("teacher1", "c9", bad));
    for (const uid of ["student1", "parent1"]) await assertFails(note(uid, "c9", "me"));

    const walkIn = (c, extra = {}) => ({ sessionId: c, studentId: "student2", teacherId: "teacher1", sessionDate: "2026-12-25",
      sessionTitle: "HSK 1", startMinutes: 600, endMinutes: 690, attended: true, joinedBy: "teacher",
      studentName: "Murid Dua", sessionCredited: false, joinedAt: serverTimestamp(), ...extra });
    const add = (uid, c, extra, id = `${c}_student2`) => setDoc(doc(as(uid), "attendance", id), walkIn(c, extra));
    await assertFails(add("teacher1", "c10"), "not their class");
    await assertFails(add("teacher1", "c9", {}, "c10_student2"), "the id names the class");
    for (const more of [{ booked: true }, { closed: true }, { classTermId: "t1" }, { attendanceStatus: "hadir" }, { status: "cancelled" }]) {
      await assertFails(add("teacher1", "c9", more));
    }
    // 2026-12-27: texts of a normal length, and never after the close.
    for (const more of [{ notes: "x".repeat(1001) }, { studentName: "x".repeat(201) }, { studentNameChinese: 5 },
      { sessionTitle: "x".repeat(201) }]) {
      await assertFails(add("teacher1", "c9", more));
    }
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), "class_sessions", "c11"), { teacherId: "teacher1", isConcluded: true }));
    for (const uid of ["teacher1", "admin1"]) await assertFails(add(uid, "c11"), "the class is closed");
    await assertSucceeds(add("teacher3", "c9", { notes: "x".repeat(1000), studentNameChinese: "丽娜" }), "the helper teacher adds a walk-in");
    await assertSucceeds(add("admin1", "c10"));
  });
  it("owner 2026-12-25: a class's attendance is read by staff, the student and their parent only", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "users", "pending9"), { role: "student", status: "pending", active: true });
      await setDoc(doc(db, "users", "childless"), { role: "parent", active: true, studentIds: [] });
      await setDoc(doc(db, "users", "childless2"), { role: "parent", active: true });
      await setDoc(doc(db, "class_sessions", "open"), { teacherId: "teacher1", generated: true, isOpen: true, isConcluded: false });
      for (const s of ["student1", "student2"]) {
        await setDoc(doc(db, "attendance", `open_${s}`), { sessionId: "open", studentId: s, studentName: "Nama Lengkap", notes: "n", booked: true });
      }
      await setDoc(doc(db, "class_rosters", "open"), { sessionId: "open", names: ["丽娜", "Budi"] });
    });
    const rec = (uid, s) => getDoc(doc(as(uid), "attendance", `open_${s}`));
    const list = (uid, field, value) => getDocs(query(collection(as(uid), "attendance"), where(field, "==", value)));
    for (const uid of ["student1", "parent1", "teacher1", "teacher3", "admin1"]) await assertSucceeds(rec(uid, "student1"));
    for (const uid of ["student1", "parent1"]) {
      // Also a classmate in the same open class.
      await assertFails(rec(uid, "student2"));
      await assertFails(list(uid, "sessionId", "open"));
      await assertSucceeds(list(uid, "studentId", "student1"));
    }
    for (const uid of ["teacher1", "admin1"]) await assertSucceeds(list(uid, "sessionId", "open"));
    // What they see instead.
    const roster = (uid) => getDoc(doc(as(uid), "class_rosters", "open"));
    const listed = (uid) => getDocs(query(collection(as(uid), "class_rosters"), where("sessionId", "==", "open")));
    for (const uid of ["student1", "student2", "parent1", "teacher3", "admin1"]) await assertSucceeds(roster(uid));
    // 2026-12-27: only of a class they can open: on the booking list, or one
    // they (their child) are on.
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      for (const c of ["empty", "hand", "hand2"]) {
        await setDoc(doc(db, "class_sessions", c), { teacherId: "teacher9", generated: c === "empty" });
      }
      await setDoc(doc(db, "attendance", "hand_student1"), { sessionId: "hand", studentId: "student1", booked: true });
      for (const c of ["hand", "hand2"]) await setDoc(doc(db, "class_rosters", c), { sessionId: c, names: ["丽娜"] });
    });
    const names = (uid, c) => getDoc(doc(as(uid), "class_rosters", c));
    for (const uid of ["student1", "parent1"]) {
      await assertSucceeds(names(uid, "empty"), "nobody in it yet");
      await assertSucceeds(names(uid, "hand"));
      await assertFails(names(uid, "hand2"));
      await assertFails(names(uid, "no_such_class"));
      // Whether somebody else is in a class is not told either.
      await assertFails(getDoc(doc(as(uid), "attendance", "hand2_student2")));
    }
    await assertFails(names("student2", "hand"));
    for (const uid of ["teacher1", "admin1"]) {
      await assertSucceeds(names(uid, "hand2"));
      await assertSucceeds(getDoc(doc(as(uid), "attendance", "hand2_student2")));
    }
    for (const uid of ["pending9", "noprofile", "teacher2"]) await assertFails(roster(uid));
    // Anyone can sign up as a parent: no names before a child is linked, and
    // nobody lists every class.
    for (const uid of ["childless", "childless2"]) await assertFails(roster(uid));
    for (const uid of ["childless", "student1", "parent1", "teacher1", "admin1"]) {
      await assertFails(getDocs(collection(as(uid), "class_rosters")));
      await assertFails(listed(uid));
    }
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "class_rosters", "open")));
    for (const uid of ["student1", "teacher1", "admin1"]) {
      await assertFails(updateDoc(doc(as(uid), "class_rosters", "open"), { names: [] }));
      await assertFails(setDoc(doc(as(uid), "class_rosters", "new"), { names: [] }));
      await assertFails(deleteDoc(doc(as(uid), "class_rosters", "open")));
    }
  });
  it("owner 2026-12-16: staff record how long a student stayed, nothing else", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "g8"), { teacherId: "teacher1", scheduleId: "sc", status: "done", isConcluded: true });
      await setDoc(doc(ctx.firestore(), "attendance", "g8_student1"), { sessionId: "g8", studentId: "student1", teacherId: "teacher1", booked: true, classTermId: "t1", sessionCredited: true, closed: true });
    });
    const ref = (who) => doc(as(who), "attendance", "g8_student1");
    await assertSucceeds(updateDoc(ref("teacher1"), { minutesAttended: 60 }));
    await assertSucceeds(updateDoc(ref("admin1"), { minutesAttended: 90 }));
    await assertSucceeds(updateDoc(ref("admin1"), { minutesAttended: deleteField() }), "back to the whole class");
    for (const bad of [10, 800, 1.5, "60"]) {
      await assertFails(updateDoc(ref("admin1"), { minutesAttended: bad }), `refuses ${bad}`);
    }
    await assertFails(updateDoc(ref("admin1"), { minutesAttended: 60, sessionCredited: false }), "no voucher field with it");
    await assertFails(updateDoc(ref("student1"), { minutesAttended: 60 }), "not the student");
  });
  it("change requests and recaps: functions write; the teacher reads their own", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "schedule_change_requests", "r1"), { teacherId: "teacher1", status: "open" });
      await setDoc(doc(ctx.firestore(), "teacher_recaps", "teacher1_202701"), { teacherId: "teacher1", held: 1 });
    });
    await assertSucceeds(getDoc(doc(as("teacher1"), "schedule_change_requests", "r1")));
    await assertFails(getDoc(doc(as("teacher3"), "schedule_change_requests", "r1")));
    await assertSucceeds(getDoc(doc(as("admin1"), "schedule_change_requests", "r1")));
    await assertFails(setDoc(doc(as("teacher1"), "schedule_change_requests", "r2"), { teacherId: "teacher1", status: "open" }));
    await assertFails(updateDoc(doc(as("admin1"), "schedule_change_requests", "r1"), { status: "done" }));
    await assertSucceeds(getDoc(doc(as("teacher1"), "teacher_recaps", "teacher1_202701")));
    await assertFails(getDoc(doc(as("student1"), "teacher_recaps", "teacher1_202701")));
    await assertFails(setDoc(doc(as("admin1"), "teacher_recaps", "teacher1_202701"), { held: 9 }));
  });
});

// Build 8: the monthly report is written by functions and read by admins.
describe("monthly report (Build 8)", () => {
  it("reports: admins read; nobody writes", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "reports", "202611"), { month: "202611", revenue: 1 });
    });
    await assertSucceeds(getDoc(doc(as("admin1"), "reports", "202611")));
    await assertFails(getDoc(doc(as("teacher1"), "reports", "202611")));
    await assertFails(getDoc(doc(as("student1"), "reports", "202611")));
    await assertFails(setDoc(doc(as("admin1"), "reports", "202612"), { revenue: 9 }));
  });
});

// Owner requests 2026-11-23: holidays, announcements, helper teachers.
describe("holidays, announcements, helper teachers (2026-11-23)", () => {
  it("holidays: signed-in users read; nobody writes", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "holidays", "2027-01-01"), { date: "2027-01-01", name: "Tahun Baru", decision: "" });
    });
    await assertSucceeds(getDoc(doc(as("student1"), "holidays", "2027-01-01")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "holidays", "2027-01-01")));
    await assertFails(setDoc(doc(as("admin1"), "holidays", "2027-01-01"), { decision: "closed" }));
  });
  it("announcements: everyone reads; only the admin writes a valid one", async () => {
    const a = { title: "Libur", body: "Tutup", audience: "all", toDate: "2027-01-01" };
    await assertSucceeds(setDoc(doc(as("admin1"), "announcements", "a1"), a));
    await assertSucceeds(getDoc(doc(as("student1"), "announcements", "a1")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "announcements", "a1")));
    await assertFails(setDoc(doc(as("teacher1"), "announcements", "a2"), a));
    await assertFails(setDoc(doc(as("admin1"), "announcements", "a3"), { ...a, audience: "everyone" }));
    await assertFails(setDoc(doc(as("admin1"), "announcements", "a4"), { title: "x", body: "y", audience: "all" }));
    await assertSucceeds(deleteDoc(doc(as("admin1"), "announcements", "a1")));
  });
  it("a helper teacher reads the session they help in; another teacher does not", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "co1"), { teacherId: "teacher1", coTeacherIds: ["teacher3"], generated: true, scheduleId: "s1", sessionDate: "2027-01-04" });
    });
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "class_sessions", "co2"), { teacherId: "teacher1", coTeacherIds: [], generated: false, sessionDate: "2027-01-04" });
    });
    await assertSucceeds(getDoc(doc(as("teacher3"), "class_sessions", "co1")));
    await assertFails(getDoc(doc(as("teacher3"), "class_sessions", "co2")));
    await assertSucceeds(getDocs(query(collection(as("teacher3"), "class_sessions"),
      where("coTeacherIds", "array-contains", "teacher3"))));
  });
});

// Owner 2026-11-24: the waiting list.
describe("waiting list (2026-11-24)", () => {
  it("the student and staff read an entry; another student does not; nobody writes", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "waitlist", "s9_student1"), { sessionId: "s9", studentId: "student1" });
    });
    await assertSucceeds(getDoc(doc(as("student1"), "waitlist", "s9_student1")));
    await assertSucceeds(getDoc(doc(as("teacher1"), "waitlist", "s9_student1")));
    await assertFails(getDoc(doc(as("student2"), "waitlist", "s9_student1")));
    await assertFails(setDoc(doc(as("student1"), "waitlist", "s9_student1"), { sessionId: "s9", studentId: "student1" }));
  });
});

// Owner 2026-11-24: unfinished paper scans.
describe("paper drafts (2026-11-24)", () => {
  it("only admins read and write a draft", async () => {
    await assertSucceeds(setDoc(doc(as("admin1"), "paper_drafts", "d1"), { fileName: "H.pdf" }));
    await assertSucceeds(getDoc(doc(as("admin1"), "paper_drafts", "d1")));
    await assertFails(getDoc(doc(as("teacher1"), "paper_drafts", "d1")));
    await assertFails(setDoc(doc(as("teacher1"), "paper_drafts", "d2"), { fileName: "x" }));
    await assertFails(getDoc(doc(as("student1"), "paper_drafts", "d1")));
  });
});

// Owner 2026-12-01: errors the app met on a device; vouchers deleted only
// through functions; the voucher-code counter is functions-only.
describe("app errors, voucher delete, voucher counter (2026-12-01)", () => {
  const err = (uid, extra = {}) => ({
    uid, email: "x@test", message: "boom", type: "StateError", stack: "at a",
    where: "zone", page: "/student", platform: "web", createdAt: serverTimestamp(), ...extra,
  });

  it("a signed-in user adds an error about themselves; only admins read and clear", async () => {
    await assertSucceeds(setDoc(doc(as("student1"), "client_errors", "e1"), err("student1")));
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e2"), err("student2")));
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e3"), err("student1", { extra: 1 })));
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e4"), err("student1", { message: "x".repeat(501) })));
    // 2026-12-10: every text field has a size limit.
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e6"), err("student1", { email: "x".repeat(201) })));
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e7"), err("student1", { type: "x".repeat(81) })));
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e8"), err("student1", { page: "x".repeat(201) })));
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e9"), err("student1", { platform: "x".repeat(21) })));
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e10"), err("student1", { page: 5 })));
    // 2026-12-11: a list has a size too; stack and where must be text.
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e11"), err("student1", { stack: ["a", "b"] })));
    await assertFails(setDoc(doc(as("student1"), "client_errors", "e12"), err("student1", { where: ["a"] })));
    await assertFails(setDoc(doc(env.unauthenticatedContext().firestore(), "client_errors", "e5"), err("nobody")));
    await assertFails(getDoc(doc(as("student1"), "client_errors", "e1")));
    await assertFails(getDoc(doc(as("teacher1"), "client_errors", "e1")));
    await assertSucceeds(getDoc(doc(as("admin1"), "client_errors", "e1")));
    await assertFails(updateDoc(doc(as("admin1"), "client_errors", "e1"), { message: "y" }));
    await assertSucceeds(deleteDoc(doc(as("admin1"), "client_errors", "e1")));
  });

  it("staff cannot delete a voucher directly; nobody touches the counter", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "student_class_terms", "t1"), { studentId: "student1", packageSize: 8, sessionsRemaining: 8 });
      await setDoc(doc(ctx.firestore(), "voucher_counters", "2026_12"), { last: 3 });
    });
    await assertFails(deleteDoc(doc(as("admin1"), "student_class_terms", "t1")));
    await assertFails(deleteDoc(doc(as("teacher1"), "student_class_terms", "t1")));
    await assertFails(getDoc(doc(as("admin1"), "voucher_counters", "2026_12")));
    await assertFails(setDoc(doc(as("admin1"), "voucher_counters", "2026_12"), { last: 0 }));
  });
});

describe("review hardening (2026-12-09)", () => {
  const term = (extra = {}) => ({
    studentId: "student1", packageSize: 8, sessionsRemaining: 8, sessionsUsed: 0,
    status: "active", startDate: "2026-12-09", deadlineDate: "2027-02-09",
    createdBy: "teacher1", ...extra,
  });

  it("a teacher adds only a fresh voucher in their own name", async () => {
    await assertSucceeds(setDoc(doc(as("teacher1"), "student_class_terms", "t1"), term()));
    await assertFails(setDoc(doc(as("teacher1"), "student_class_terms", "t2"), term({ createdBy: "teacher3" })));
    await assertFails(setDoc(doc(as("teacher1"), "student_class_terms", "t3"), term({ sourceInvoiceId: "inv_x" })));
    await assertFails(setDoc(doc(as("teacher1"), "student_class_terms", "t4"), term({ packageSize: 99, sessionsRemaining: 99 })));
    await assertFails(setDoc(doc(as("teacher1"), "student_class_terms", "t5"), term({ sessionsUsed: 2 })));
    await assertSucceeds(setDoc(doc(as("admin1"), "student_class_terms", "t6"), term({ createdBy: "admin1", sourceInvoiceId: "inv_a" })));
  });

  it("only an admin opens a voucher moved from paper", async () => {
    await assertFails(setDoc(doc(as("teacher1"), "student_class_terms", "p1"), term({ source: "before_app" })));
    await assertFails(setDoc(doc(as("teacher1"), "student_class_terms", "p2"), term({ ledgerBaseUsed: 3 })));
    const paper = doc(as("admin1"), "student_class_terms", "p3");
    await assertSucceeds(setDoc(paper, term({ createdBy: "admin1", source: "before_app" })));
    await assertSucceeds(updateDoc(paper, { sessionsRemaining: 5, sessionsUsed: 3, ledgerBaseUsed: 3 }));
  });

  it("a teacher links an invoice once and cannot change sessions or dates", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "student_class_terms", "t1"), term());
      await setDoc(doc(ctx.firestore(), "invoices", "inv_1"), { studentId: "student1", amount: 1, status: "pending", classTermId: "t1" });
      // 2026-12-10: an invoice of another voucher, and one of another student.
      await setDoc(doc(ctx.firestore(), "invoices", "inv_other_term"), { studentId: "student1", amount: 1, status: "pending", classTermId: "t9" });
      await setDoc(doc(ctx.firestore(), "invoices", "inv_other_student"), { studentId: "student2", amount: 1, status: "pending", classTermId: "t1" });
    });
    await assertFails(updateDoc(doc(as("teacher1"), "student_class_terms", "t1"), { sourceInvoiceId: "inv_other_term" }));
    await assertFails(updateDoc(doc(as("teacher1"), "student_class_terms", "t1"), { sourceInvoiceId: "inv_other_student" }));
    await assertFails(updateDoc(doc(as("teacher1"), "student_class_terms", "t1"), { sessionsRemaining: 16 }));
    await assertFails(updateDoc(doc(as("teacher1"), "student_class_terms", "t1"), { deadlineDate: "2030-01-01" }));
    await assertFails(updateDoc(doc(as("teacher1"), "student_class_terms", "t1"), { sourceInvoiceId: "missing" }));
    await assertFails(updateDoc(doc(as("teacher3"), "student_class_terms", "t1"), { sourceInvoiceId: "inv_1" }));
    await assertSucceeds(updateDoc(doc(as("teacher1"), "student_class_terms", "t1"), { sourceInvoiceId: "inv_1" }));
    await assertFails(updateDoc(doc(as("teacher1"), "student_class_terms", "t1"), { sourceInvoiceId: "inv_1b" }));
    await assertSucceeds(updateDoc(doc(as("admin1"), "student_class_terms", "t1"), { sessionsRemaining: 7 }));
  });

  it("teachers post only staff broadcasts; admins post anything", async () => {
    const n = (extra) => ({ userId: "", forRole: "teacher", title: "t", body: "", kind: "session", read: false, ...extra });
    await assertSucceeds(setDoc(doc(as("teacher1"), "notifications", "a"), n()));
    await assertFails(setDoc(doc(as("teacher1"), "notifications", "b"), n({ forRole: "all" })));
    await assertFails(setDoc(doc(as("teacher1"), "notifications", "c"), n({ forRole: "student" })));
    await assertFails(setDoc(doc(as("teacher1"), "notifications", "d"), n({ userId: "student1" })));
    await assertFails(setDoc(doc(as("teacher1"), "notifications", "e"), n({ kind: "payment" })));
    await assertSucceeds(setDoc(doc(as("admin1"), "notifications", "f"), n({ forRole: "all" })));
  });

  it("a student cannot set who pays for them", async () => {
    await assertFails(updateDoc(doc(as("student1"), "users", "student1"), { linkedParentUid: "teacher1" }));
    await assertFails(updateDoc(doc(as("student1"), "users", "student1"), { linkedParentName: "X" }));
    await assertSucceeds(updateDoc(doc(as("student1"), "users", "student1"), { whatsapp: "0812" }));
  });

  it("a staff account clears its own must-change flag", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), "users", "teacher1"), { mustChangePassword: true });
    });
    await assertSucceeds(updateDoc(doc(as("teacher1"), "users", "teacher1"), { mustChangePassword: false }));
  });
});

describe("error alerts (2026-12-10)", () => {
  it("only admins read job heartbeats; nobody writes them", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "system_health", "expireVouchers"), { job: "expireVouchers" });
    });
    await assertSucceeds(getDoc(doc(as("admin1"), "system_health", "expireVouchers")));
    await assertFails(getDoc(doc(as("teacher1"), "system_health", "expireVouchers")));
    await assertFails(getDoc(doc(as("student1"), "system_health", "expireVouchers")));
    await assertFails(setDoc(doc(as("admin1"), "system_health", "expireVouchers"), { lastError: "" }));
    await assertFails(deleteDoc(doc(as("admin1"), "system_health", "expireVouchers")));
  });
});

// Owner 2026-12-22: an admin's preview account reads what the previewed
// person reads and writes nothing at all.
describe("preview accounts (2026-12-22)", () => {
  const inAnHour = () => Timestamp.fromMillis(Date.now() + 3600000);
  const account = (kind, previewOf, extra = {}) => ({
    role: `preview_${kind}`, previewOwner: "admin1", previewOf, name: "Admin", email: "p@test", active: true,
    level: "HSK 1", previewUntil: inAnHour(), previewSession: "s", listed: false, ...extra,
  });
  const PREVIEWS = {
    pv_student1: account("student", "student1"),
    pv_sample_s: account("student", ""),
    pv_teacher1: account("teacher", "teacher1"),
    pv_sample_t: account("teacher", ""),
    pv_parent1: account("parent", "parent1"),
    pv_sample_p: account("parent", "", { studentIds: ["pv_sample_s"] }),
    pv_old_p: account("parent", "parent1", { previewUntil: Timestamp.fromMillis(Date.now() - 1000) }),
    pv_off_p: account("parent", "parent1", { active: false }),
    pv_orphan_p: account("parent", "parent1", { previewOwner: "teacher3" }),
    pv_old_s: account("student", "student1", { previewUntil: Timestamp.fromMillis(Date.now() - 1000) }),
    pv_old_t: account("teacher", "teacher1", { previewUntil: Timestamp.fromMillis(Date.now() - 1000) }),
    pv_never: account("teacher", "teacher1", { previewUntil: null }),
    pv_off: account("teacher", "teacher1", { active: false }),
    pv_orphan: account("teacher", "teacher1", { previewOwner: "teacher3" }),
  };
  const CLOSED = ["pv_old_s", "pv_old_t", "pv_never", "pv_off", "pv_orphan", "pv_old_p", "pv_off_p", "pv_orphan_p"];

  // Personal records: one of student1 / teacher1, one of student2 / teacher3.
  const BY_STUDENT = ["exercise_assignments", "exercise_results", "exercise_attempts", "student_progress",
    "invoices", "grades", "student_class_terms", "voucher_history", "waitlist", "progress_notes",
    "quiz_results", "test_attempts", "test_results", "level_promotions"];
  const BY_UID = ["exercise_mistakes", "progress_summary", "promotion_progress", "quiz_progress"];
  const STAFF_ONLY = ["question_bank", "bank_sheets", "exercise_levels", "level_paths", "teacher_days_off",
    "test_formats", "test_codes", "test_sessions", "session_notes", "marking_items"];
  const NOBODY = ["exercise_answers", "mistake_sessions", "quiz_attempts", "quiz_words", "schedule_locks", "rate_limits"];
  const ADMIN_ONLY = ["reports", "audit_logs", "client_errors", "system_health", "paper_drafts", "placement_results",
    "placement_contacts"];
  const CONTENT = ["lessons", "quizzes", "exercises", "schedules", "holidays", "announcements"];

  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const put = (path, data) => setDoc(doc(db, path), data);
      for (const [uid, data] of Object.entries(PREVIEWS)) await put(`users/${uid}`, data);
      for (const n of ["1", "2"]) {
        const own = { studentId: `student${n}`, status: "waiting" };
        for (const col of BY_STUDENT) await put(`${col}/x${n}`, own);
        for (const col of BY_UID) await put(`${col}/student${n}`, own);
        await put(`users/student${n}/level_history/h`, { to: "HSK 1" });
        await put(`evaluations/x${n}`, { studentId: `student${n}`, status: "published" });
        await put(`leaderboards/L${n}`, { code: `L${n}` });
        await put(`leaderboards/L${n}/entries/e`, { score: 1 });
        await put(`test_results/L${n}_student${n}`, { studentId: `student${n}` });
      }
      await put("evaluations/draft", { studentId: "student1", status: "draft" });
      for (const col of [...STAFF_ONLY, ...NOBODY, ...ADMIN_ONLY, ...CONTENT]) await put(`${col}/x`, { teacherId: "teacher3" });
      for (const t of ["teacher1", "teacher3"]) {
        for (const col of ["schedule_change_requests", "teacher_recaps"]) await put(`${col}/${t}`, { teacherId: t });
        await put(`class_sessions/own_${t}`, { teacherId: t, isOpen: false, isConcluded: true });
      }
      await put("class_sessions/helped", { teacherId: "teacher3", coTeacherIds: ["teacher1"], isConcluded: true });
      await put("class_sessions/gen", { teacherId: "teacher3", generated: true, isOpen: true });
      for (const c of ["gen", "own_teacher3", "own_teacher1"]) await put(`class_rosters/${c}`, { sessionId: c, names: ["丽娜"] });
      await put("attendance/own_teacher3_student1", { studentId: "student1", sessionId: "own_teacher3" });
      await put("attendance/own_teacher3_student2", { studentId: "student2", sessionId: "own_teacher3" });
      await put("attendance/own_teacher1_student2", { studentId: "student2", sessionId: "own_teacher1" });
      await put("attendance/gen_student2", { studentId: "student2", sessionId: "gen" });
      for (const uid of ["student1", ...Object.keys(PREVIEWS)]) await put(`push_tokens/tok_${uid}`, { uid, platform: "web" });
      await put("materials/pub", { status: "published" });
      await put("materials/draft", { status: "draft" });
      await put("settings/scheduling", { minGapMinutes: 0 });
    });
  });

  const reads = async (uid, paths) => {
    for (const path of paths) {
      await getDoc(doc(as(uid), path)).catch((e) => { throw new Error(`${uid} must read ${path}: ${e.message}`); });
    }
  };
  const refused = async (uid, paths) => {
    for (const path of paths) {
      await assertFails(getDoc(doc(as(uid), path))).catch(() => { throw new Error(`${uid} must not read ${path}`); });
    }
  };
  const size = async (uid, col, want, ...filters) => {
    const snap = await assertSucceeds(getDocs(query(collection(as(uid), col), ...filters)));
    if (snap.size !== want) throw new Error(`${uid} ${col}: expected ${want}, got ${snap.size}`);
  };
  const studentPaths = (n) => [...BY_STUDENT.map((c) => `${c}/x${n}`), ...BY_UID.map((c) => `${c}/student${n}`),
    `users/student${n}`, `evaluations/x${n}`, `leaderboards/L${n}`,
    `leaderboards/L${n}/entries/e`, `test_results/L${n}_student${n}`];
  const everywhere = [...CONTENT.map((c) => `${c}/x`), "class_rosters/gen", "materials/pub", "settings/scheduling", "settings/pricing"];

  it("viewing a student: that student's records, no one else's", async () => {
    await reads("pv_student1", [...studentPaths("1"), ...everywhere, "users/teacher1", "users/pv_student1",
      "class_sessions/gen", "class_sessions/own_teacher3", "attendance/own_teacher3_student1", "notifications/n_student_direct",
      "class_rosters/own_teacher3"]);
    await refused("pv_student1", ["class_rosters/own_teacher1"]);
    // Classmates come from class_rosters, never from their records.
    await refused("pv_student1", ["users/student1/level_history/h", "attendance/own_teacher3_student2", "attendance/gen_student2",
...studentPaths("2"), "users/parent1", "users/pv_sample_s", "evaluations/draft",
      "materials/draft", "class_sessions/own_teacher1", "class_sessions/helped", "attendance/own_teacher1_student2",
      "schedule_change_requests/teacher1", "teacher_recaps/teacher1", "notifications/n_teacher_direct",
      "notifications/n_admin_bcast"]);
    // As the app asks for them.
    await size("pv_student1", "exercise_assignments", 1, where("studentId", "==", "student1"));
    await size("pv_student1", "attendance", 1, where("studentId", "==", "student1"));
    await size("pv_student1", "class_sessions", 1, where("generated", "==", true));
    await size("pv_student1", "notifications", 1, where("userId", "==", "student1"));
    await size("pv_student1", "notifications", 2, where("userId", "==", ""), where("forRole", "in", ["student", "all"]));
    await assertFails(getDocs(query(collection(as("pv_student1"), "exercise_assignments"), where("studentId", "==", "student2"))));
    await assertFails(getDocs(query(collection(as("pv_student1"), "users"), where("role", "==", "student"))));
  });

  it("the sample student: the centre's content, no person's records", async () => {
    await reads("pv_sample_s", [...everywhere, "class_sessions/gen", "quiz_progress/pv_sample_s", "progress_summary/pv_sample_s"]);
    await refused("pv_sample_s", [...studentPaths("1"), ...studentPaths("2"), "class_sessions/own_teacher3",
      "attendance/own_teacher3_student1", "notifications/n_student_direct"]);
    // The app asks for "mine", with the account's own id: empty, not refused.
    for (const col of [...BY_STUDENT.filter((c) => !["exercise_attempts", "quiz_results"].includes(c)), "attendance"]) {
      await size("pv_sample_s", col, 0, where("studentId", "==", "pv_sample_s"));
    }
    await reads("pv_sample_s", BY_UID.map((c) => `${c}/pv_sample_s`));
    await size("pv_sample_s", "class_sessions", 1, where("generated", "==", true));
    await size("pv_sample_s", "notifications", 0, where("userId", "==", "pv_sample_s"));
    await size("pv_sample_s", "notifications", 2, where("userId", "==", ""), where("forRole", "in", ["student", "all"]));
  });

  it("viewing a teacher: what that teacher reads", async () => {
    const same = [...studentPaths("1"), ...studentPaths("2"), ...STAFF_ONLY.map((c) => `${c}/x`), ...everywhere,
      "users/teacher1", "evaluations/draft", "materials/draft", "class_sessions/own_teacher1", "class_sessions/helped",
      "schedule_change_requests/teacher1", "teacher_recaps/teacher1", "attendance/own_teacher1_student2",
      "notifications/n_teacher_direct"];
    await reads("teacher1", same); // the control
    await reads("pv_teacher1", same);
    await refused("pv_teacher1", ["users/teacher3", "users/admin1", "users/parent1", "class_sessions/own_teacher3",
      "schedule_change_requests/teacher3", "teacher_recaps/teacher3", "notifications/n_student_direct",
      "notifications/n_admin_bcast"]);
    await size("pv_teacher1", "users", 2, where("role", "==", "student"));
    await size("pv_teacher1", "class_sessions", 1, where("teacherId", "==", "teacher1"));
    await size("pv_teacher1", "class_sessions", 1, where("coTeacherIds", "array-contains", "teacher1"));
    for (const col of ["exercise_levels", "marking_items"]) await size("pv_teacher1", col, 1);
    await size("pv_teacher1", "attendance", 4);
    await size("pv_teacher1", "notifications", 1, where("userId", "==", "teacher1"));
  });

  it("the sample teacher: the lists every teacher has, no teacher's own", async () => {
    await reads("pv_sample_t", [...studentPaths("1"), ...STAFF_ONLY.map((c) => `${c}/x`)]);
    await refused("pv_sample_t", ["class_sessions/own_teacher1", "class_sessions/helped", "teacher_recaps/teacher1",
      "schedule_change_requests/teacher1", "notifications/n_teacher_direct", "users/teacher1"]);
    for (const col of ["class_sessions", "schedule_change_requests", "teacher_recaps"]) {
      await size("pv_sample_t", col, 0, where("teacherId", "==", "pv_sample_t"));
    }
    await size("pv_sample_t", "class_sessions", 0, where("coTeacherIds", "array-contains", "pv_sample_t"));
    await size("pv_sample_t", "notifications", 0, where("userId", "==", "pv_sample_t"));
  });

  // Owner 2026-12-23: a previewed parent, held against the real one.
  const PARENT_LISTS = ["exercise_results", "invoices", "grades", "student_class_terms", "voucher_history", "waitlist",
    "progress_notes", "test_results", "attendance"];
  it("viewing a parent: what that parent reads about the children, no more", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "notifications", "n_parent_direct"), { userId: "parent1", forRole: "parent", read: false });
    });
    const paths = [...new Set([...studentPaths("1"), ...studentPaths("2"), ...everywhere, ...STAFF_ONLY.map((c) => `${c}/x`),
      ...NOBODY.map((c) => `${c}/x`), ...ADMIN_ONLY.map((c) => `${c}/x`), "users/parent1", "users/teacher1", "users/admin1",
      "users/pv_sample_s", "evaluations/draft", "materials/draft", "class_sessions/gen", "class_sessions/helped",
      "class_sessions/own_teacher1", "class_sessions/own_teacher3", "attendance/own_teacher3_student1",
      "attendance/own_teacher3_student2", "attendance/own_teacher1_student2", "attendance/gen_student2",
      "schedule_change_requests/teacher1", "teacher_recaps/teacher1", "notifications/n_parent_direct",
      "notifications/n_student_direct", "notifications/n_teacher_direct", "notifications/n_admin_bcast",
      "notifications/n_student_bcast", "notifications/n_all_bcast"])];
    const may = async (uid, path) => getDoc(doc(as(uid), path)).then(() => true, () => false);
    let open = 0;
    for (const path of paths) {
      const [real, shown] = [await may("parent1", path), await may("pv_parent1", path)];
      if (real !== shown) throw new Error(`${path}: the parent ${real}, the preview ${shown}`);
      if (real) open++;
    }
    if (open < 30) throw new Error(`the control read only ${open} documents`);
    await reads("pv_parent1", ["users/student1", "progress_summary/student1", "exercise_results/x1", "notifications/n_parent_direct"]);
    await refused("pv_parent1", ["users/student2", "progress_summary/student2", "exercise_results/x2", "grades/x2"]);
    // As the app asks for them.
    for (const uid of ["parent1", "pv_parent1"]) {
      for (const col of PARENT_LISTS) {
        const want = col === "test_results" ? 2 : 1;
        await size(uid, col, want, where("studentId", "==", "student1"));
        await assertFails(getDocs(query(collection(as(uid), col), where("studentId", "==", "student2"))));
      }
      await size(uid, "class_sessions", 1, where("generated", "==", true));
      await size(uid, "notifications", 1, where("userId", "==", "parent1"));
      await assertFails(getDocs(query(collection(as(uid), "users"), where("role", "==", "student"))));
    }
  });

  it("the sample parent: the admin's sample student, no real child", async () => {
    await reads("pv_sample_p", [...everywhere, "users/pv_sample_s", "class_sessions/gen", "progress_summary/pv_sample_s",
      "quiz_progress/pv_sample_s"]);
    await refused("pv_sample_p", [...studentPaths("1").filter((p) => !p.startsWith("leaderboards")), "users/parent1",
      "class_sessions/own_teacher1", "attendance/own_teacher3_student1", "notifications/n_student_direct"]);
    for (const col of PARENT_LISTS) await size("pv_sample_p", col, 0, where("studentId", "==", "pv_sample_s"));
    await size("pv_sample_p", "class_sessions", 1, where("generated", "==", true));
    await size("pv_sample_p", "notifications", 0, where("userId", "==", "pv_sample_p"));
  });

  it("closed (time up, never opened, off, owner no admin): no personal data", async () => {
    for (const uid of CLOSED) {
      await refused(uid, [...studentPaths("1"), ...STAFF_ONLY.map((c) => `${c}/x`), "users/teacher1",
        "class_sessions/own_teacher1", "class_sessions/own_teacher3", "class_sessions/gen", "teacher_recaps/teacher1",
        "attendance/own_teacher3_student1", "notifications/n_student_direct", "notifications/n_teacher_direct",
        "notifications/n_student_bcast", "materials/draft", "class_rosters/gen"]);
      await reads(uid, [`users/${uid}`]); // how the app learns that it is over
    }
  });

  it("no preview reads what only admins or nobody reads", async () => {
    for (const uid of Object.keys(PREVIEWS)) {
      await refused(uid, [...NOBODY, ...ADMIN_ONLY].map((c) => `${c}/x`));
    }
  });

  it("every write in the rules file is refused", async () => {
    // The collections come from the file itself, so a new one is tested too.
    const rules = readFileSync(new URL("../firestore.rules", import.meta.url), "utf8");
    const cols = [...rules.matchAll(/^ {4}match \/([^ ]+) \{/gm)].map((m) => m[1].split("/"))
      .map((p) => (p.length > 2 ? [p[0], "student1", p[2]].join("/") : p[0]));
    cols.push("leaderboards/L1/entries");
    if (cols.length < 50) throw new Error(`only ${cols.length} collections found`);
    const ids = Object.keys(PREVIEWS);
    // A document that belongs to the caller in every way a rule looks at.
    const owned = (id) => ({ uid: id, studentId: id, teacherId: id, createdBy: id, userId: id, forRole: "all",
      read: false, booked: false, sourceInvoiceId: "", isConcluded: false, status: "pending" });
    await env.withSecurityRulesDisabled(async (ctx) => {
      for (const col of new Set(cols)) {
        for (const id of ids) {
          if (col !== "users") await setDoc(doc(ctx.firestore(), col, `of_${id}`), owned(id));
        }
      }
    });
    for (const col of new Set(cols)) {
      for (const id of ids) {
        const target = col === "users" ? id : `of_${id}`;
        const tries = {
          create: () => setDoc(doc(as(id), col, `new_${id}`), owned(id)),
          update: () => updateDoc(doc(as(id), col, target), col === "users" ? { phone: "1" } : { read: true }),
          delete: () => deleteDoc(doc(as(id), col, target)),
        };
        for (const [name, run] of Object.entries(tries)) {
          await assertFails(run()).catch(() => { throw new Error(`${id} may ${name} in ${col}`); });
        }
      }
    }
  });

  it("the writes real people may do are refused for a preview, in its own or the person's name", async () => {
    const now = () => Timestamp.now();
    const pkg = (id) => ({ title: "P", teacherId: id, questions: [], bankSheets: ["S1"], bankQuestionIds: [] });
    // [who may do it, the write in the name of `me`]
    const WRITES = {
      "own profile": ["student1", (db, me) => updateDoc(doc(db, "users", me), { phone: "0812" })],
      "teacher profile": ["teacher1", (db, me) => updateDoc(doc(db, "users", me), { availability: {} })],
      "read notice": ["student1", (db) => updateDoc(doc(db, "notifications", "n_student_direct"), { read: true })],
      "read broadcast": ["student1", (db) => updateDoc(doc(db, "notifications", "n_all_bcast"), { read: true })],
      "read teacher notice": ["teacher1", (db) => updateDoc(doc(db, "notifications", "n_teacher_direct"), { read: true })],
      "staff notice": ["teacher1", (db) => setDoc(doc(db, "notifications", "w"), { userId: "", forRole: "teacher", kind: "session" })],
      "lesson progress": ["student1", (db, me) => setDoc(doc(db, "student_progress", "w"), { studentId: me, lessonId: "l" })],
      "lesson progress again": ["student1", (db, me) => updateDoc(doc(db, "student_progress", "x1"), { studentId: me, done: true })],
      "push token": ["student1", (db, me) => setDoc(doc(db, "push_tokens", "w"), { uid: me, platform: "web", updatedAt: now() })],
      "push token again": ["student1", (db, me) => updateDoc(doc(db, "push_tokens", `tok_${me}`), { platform: "android", updatedAt: now() })],
      "app error": ["student1", (db, me) => setDoc(doc(db, "client_errors", "w"), { uid: me, message: "m", createdAt: serverTimestamp() })],
      "class seats": ["admin1", (db) => updateDoc(doc(db, "class_sessions", "gen"), { capacity: 5 })],
      "class removed": ["teacher1", (db) => deleteDoc(doc(db, "class_sessions", "w"))],
      "walk-in": ["teacher3", (db) => setDoc(doc(db, "attendance", "gen_student1"), { sessionId: "gen",
        studentId: "student1", joinedBy: "teacher", sessionCredited: false, attended: true })],
      "day off": ["teacher1", (db, me) => setDoc(doc(db, "teacher_days_off", "w"), { teacherId: me, date: "2026-12-22" })],
      "lesson": ["teacher1", (db) => setDoc(doc(db, "lessons", "w"), { title: "L" })],
      "package": ["teacher1", (db, me) => setDoc(doc(db, "exercises", "w"), pkg(me))],
      "assignment": ["teacher1", (db) => setDoc(doc(db, "exercise_assignments", "w"), { studentId: "student1", exerciseId: "ex" })],
      "assignment removed": ["teacher1", (db) => deleteDoc(doc(db, "exercise_assignments", "x1"))],
      "invoice": ["teacher1", (db, me) => setDoc(doc(db, "invoices", "w"), { studentId: "student1", item: "book", kind: "book",
        packageSize: 0, sessions: 0, amount: 1000, status: "pending", paymentMethod: "manual", createdBy: me })],
      "voucher": ["teacher1", (db, me) => setDoc(doc(db, "student_class_terms", "w"), { studentId: "student1", packageSize: 8,
        sessionsRemaining: 8, sessionsUsed: 0, startDate: "", deadlineDate: "", createdBy: me, status: "active" })],
      "grade": ["teacher1", (db) => setDoc(doc(db, "grades", "w"), { studentId: "student1", score: 1 })],
      "evaluation": ["teacher1", (db) => updateDoc(doc(db, "evaluations", "draft"), { status: "published" })],
      "material": ["teacher1", (db) => setDoc(doc(db, "materials", "w"), { status: "draft" })],
      "question": ["teacher1", (db, me) => setDoc(doc(db, "question_bank", "w"), { type: "essay", createdBy: me })],
      "question used": ["teacher1", (db) => updateDoc(doc(db, "question_bank", "x"), { usageCount: 1 })],
      "level bundle": ["teacher1", (db) => setDoc(doc(db, "exercise_levels", "w"), { name: "L" })],
      "stay time": ["teacher1", (db) => updateDoc(doc(db, "attendance", "own_teacher1_student2"), { minutesAttended: 60 })],
      "walk-in removed": ["teacher1", (db) => deleteDoc(doc(db, "attendance", "own_teacher1_student2"))],
      "progress note": ["teacher1", (db, me) => setDoc(doc(db, "progress_notes", "w"), { studentId: "student1", teacherId: me,
        teacherName: me === "teacher1" ? "Guru Satu" : "Admin", text: "t" })],
      "class note": ["teacher1", (db, me) => setDoc(doc(db, "session_notes", "own_teacher1"), { sessionId: "own_teacher1", note: "n",
        updatedBy: me, updatedAt: serverTimestamp() })],
      "link code": ["teacher1", (db, me) => setDoc(doc(db, "teacher_link_codes", "w"), { teacherId: me })],
      "link state": ["teacher1", (db, me) => setDoc(doc(db, "teacher_link_state", me), { code: "w" })],
      "prices": ["admin1", (db) => setDoc(doc(db, "settings", "pricing"), { package8: 1 })],
    };
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), "class_sessions", "w"), { teacherId: "teacher1", scheduleId: "" }));
    for (const [name, [, write]] of Object.entries(WRITES)) {
      for (const [uid, p] of Object.entries(PREVIEWS)) {
        for (const me of new Set([uid, p.previewOf || uid])) {
          await assertFails(write(as(uid), me)).catch(() => { throw new Error(`${uid}: ${name} as ${me}`); });
        }
      }
    }
    // The control: each of these is a write that works for the real role.
    for (const [name, [uid, write]] of Object.entries(WRITES)) {
      await write(as(uid), uid).catch((e) => { throw new Error(`control ${name}: ${e.message}`); });
    }
  });

  it("the helpers that open reads for a preview are in no write rule", () => {
    const rules = readFileSync(new URL("../firestore.rules", import.meta.url), "utf8");
    for (const [rule] of rules.matchAll(/allow (?!(?:read|get|list):)[a-z, ]+:[^;]*;/g)) {
      if (/readsAsStaff|isParentOf|standsFor|previewReads|previewOn|previewSelf|(?<!!)isPreview/.test(rule)) {
        throw new Error(`read-only helper in a write rule: ${rule}`);
      }
    }
  });

  it("nobody makes or becomes a preview account from the app", async () => {
    await assertFails(setDoc(doc(as("newbie"), "users", "newbie"), account("teacher", "teacher1")));
    await assertFails(updateDoc(doc(as("student1"), "users", "student1"), { role: "preview_teacher" }));
    await assertFails(setDoc(doc(as("admin1"), "users", "pv_new"), account("teacher", "")));
    // Not an admin either: startPreview hands out the sign-in of an account
    // with a preview role, so nobody may be given one, nor one be edited.
    for (const uid of ["admin1", "teacher1", "student1"]) {
      await assertFails(updateDoc(doc(as("admin1"), "users", uid), { role: "preview_teacher", previewOwner: "admin1" }));
    }
    for (const change of [{ previewUntil: inAnHour() }, { previewOwner: "admin2" }, { previewOf: "student2" }, { role: "teacher" }]) {
      await assertFails(updateDoc(doc(as("admin1"), "users", "pv_student1"), change));
    }
    // Review 2026-12-26: not even the admin, straight from the app (no history).
    await assertFails(updateDoc(doc(as("admin1"), "users", "student1"), { level: "HSK 2" }));
    await assertSucceeds(updateDoc(doc(as("admin1"), "users", "student1"), { parentName: "Ibu Sari" }));
    // The fields alone give a real account nothing.
    await assertSucceeds(updateDoc(doc(as("student1"), "users", "student1"),
      { previewOf: "student2", previewOwner: "admin1", previewUntil: inAnHour() }));
    await refused("student1", ["grades/x2", "progress_summary/student2"]);
  });
});
