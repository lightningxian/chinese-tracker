"use strict";

/**
 * Build 6 (docs/PLAN.md §4): the weekly timetable and booking as pure
 * logic. index.js reads and writes the documents. Spec: backlog §4
 * (JD-01, JD-02, VC-04).
 *
 * Times of day are minutes after midnight; dates are Jakarta days
 * `YYYY-MM-DD`; weekdays run 1 (Monday) to 7 (Sunday).
 */

const DAY_MS = 24 * 60 * 60 * 1000;
const JAKARTA_OFFSET_MS = 7 * 60 * 60 * 1000;
const WEEKDAY_NAMES = ["", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday",
  "Saturday", "Sunday"];
const WEEKDAY_NAMES_ID = ["", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"];
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const MONTHS_ID = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"];
const DEFAULTS = {minGapMinutes: 0, weeklyHoursWarning: 20, defaultCapacity: 8,
  bookingCutoffMinutes: 0};

function jakartaDate(ms) {
  return new Date(ms + JAKARTA_OFFSET_MS).toISOString().slice(0, 10);
}

/** Weekday 1..7 of a `YYYY-MM-DD` day. */
function weekdayOf(date) {
  const d = new Date(`${date}T00:00:00Z`).getUTCDay();
  return d === 0 ? 7 : d;
}

function addDays(date, n) {
  return new Date(Date.parse(`${date}T00:00:00Z`) + n * DAY_MS).toISOString().slice(0, 10);
}

/** `16:00` from 960. */
function clock(minutes) {
  const m = Math.max(0, Math.round(Number(minutes) || 0));
  return `${String(Math.floor(m / 60)).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`;
}

/** `Monday 28 Dec 2026` / `Senin 28 Des 2026` from `2026-12-28`. */
function dateLabel(date, indonesian = false) {
  const [y, m, d] = String(date).split("-").map(Number);
  const day = (indonesian ? WEEKDAY_NAMES_ID : WEEKDAY_NAMES)[weekdayOf(date)] || "";
  return `${day} ${d} ${(indonesian ? MONTHS_ID : MONTHS)[m - 1] || ""} ${y}`;
}

/** The name of a day the admin closed without a reason (the app shows its own
 * word for it). */
const NO_REASON = "Centre closed";

/** The announcement of a closed day, or of a holiday on which classes run. */
function dayTexts(date, closed, name = "") {
  const [on, onId] = [dateLabel(date), dateLabel(date, true)];
  return closed ? {
    title: `No classes on ${on}`,
    body: `${name ? `${name}. ` : ""}The centre is closed on ${on}. ` +
      "Booked sessions go back to your voucher.",
    titleId: `Tidak ada kelas pada ${onId}`,
    bodyId: `${name ? `${name}. ` : ""}Pusat belajar tutup pada ${onId}. ` +
      "Sesi yang sudah dipesan kembali ke voucher Anda.",
  } : {
    title: `Classes run on ${on}`,
    body: `${name ? `${name}: the` : "The"} centre is open on ${on} and classes run as usual.`,
    titleId: `Kelas tetap berjalan pada ${onId}`,
    bodyId: `${name ? `${name}: pusat` : "Pusat"} belajar buka pada ${onId} dan kelas berjalan seperti biasa.`,
  };
}

/** Epoch ms of a Jakarta day and minute (a session's start). */
function startMs(date, minutes) {
  return Date.parse(`${date}T00:00:00Z`) - JAKARTA_OFFSET_MS + Number(minutes) * 60000;
}

/**
 * Two time ranges on the same day overlap, widened by the gap: a teacher
 * or a room needs [gap] minutes between two classes.
 */
function overlaps(a, b, gapMinutes = 0) {
  const g = Number(gapMinutes) || 0;
  return a.startMinutes < b.endMinutes + g && b.startMinutes < a.endMinutes + g;
}

/** Whether [start, end] sits inside one of the day's availability windows. */
function insideAvailability(windows, startMinutes, endMinutes) {
  return (windows || []).some((w) =>
    Number(w.startMinutes) <= startMinutes && endMinutes <= Number(w.endMinutes));
}

/** Basic checks of a schedule form. @return {Array<{code, text, textId}>} */
function validate(s, teacher) {
  const out = [];
  if (!(s.weekday >= 1 && s.weekday <= 7)) {
    out.push({code: "weekday", text: "Pick a weekday.", textId: "Pilih hari."});
  }
  if (!(Number(s.endMinutes) > Number(s.startMinutes))) {
    out.push({code: "time", text: "The class must end after it starts.",
      textId: "Jam selesai harus setelah jam mulai."});
  }
  if (!(Number(s.capacity) >= 1)) {
    out.push({code: "capacity", text: "At least 1 seat.", textId: "Minimal 1 kursi."});
  }
  if (!String(s.className || "").trim()) {
    out.push({code: "name", text: "Give the class a name.", textId: "Beri nama kelas."});
  }
  if (!s.teacherId) out.push({code: "teacher", text: "Pick a teacher.", textId: "Pilih guru."});
  if (!String(s.room || "").trim()) {
    out.push({code: "room", text: "Pick a room.", textId: "Pilih ruangan."});
  }
  if (s.validFrom && s.validTo && s.validTo < s.validFrom) {
    out.push({code: "period", text: "The period ends before it starts.",
      textId: "Masa berlaku berakhir sebelum dimulai."});
  }
  out.push(...levelReasons(s.level, teacher));
  return out;
}

/** The level a teacher does not teach (no levels on the profile = every level). */
function levelReasons(level, teacher) {
  const levels = (teacher && teacher.levels) || [];
  if (!level || !levels.length || levels.includes(level)) return [];
  const list = levels.join(", ");
  return [{code: "level", text: `${teacher.name || "The teacher"} does not teach ${level} (${list}).`,
    textId: `${teacher.name || "Guru ini"} tidak mengajar ${level} (${list}).`}];
}

/**
 * Owner 2026-11-23: a class may have helper teachers besides its main
 * teacher. Unique, not the main teacher, at most 3.
 */
function cleanCoTeachers(ids, primary) {
  const out = [];
  for (const raw of Array.isArray(ids) ? ids : []) {
    const id = String(raw || "").trim();
    if (!id || id.includes("/") || id === primary || out.includes(id)) continue;
    out.push(id);
  }
  return out.slice(0, 3);
}

/** The most seats of one class (the same number as in firestore.rules). */
const MAX_CAPACITY = 200;

/** A room name for comparing: "main " and "Main" are one room. */
const roomKey = (room) => String(room || "").trim().replace(/\s+/g, " ").toLowerCase();

/**
 * [room] as the centre's list spells it, so a clash is found whatever way it
 * was typed; a room that is not on the list comes back trimmed and short.
 */
function roomName(room, rooms) {
  return (rooms || []).find((r) => roomKey(r) === roomKey(room)) ||
    String(room || "").trim().replace(/\s+/g, " ").slice(0, 60);
}

/** Every teacher of a schedule or session: the main one, then the helpers. */
function teachersOf(x) {
  return [x.teacherId, ...((x && x.coTeacherIds) || [])].filter(Boolean);
}

/**
 * When the teacher-readiness switch is off (owner 2026-11-23: teachers are
 * taken as ready all the time), free times are looked for in the centre's
 * opening hours instead of a teacher's availability.
 */
const OPEN_HOURS = {startMinutes: 8 * 60, endMinutes: 21 * 60};
function openAllWeek() {
  const out = {};
  for (let d = 1; d <= 7; d += 1) out[String(d)] = [{...OPEN_HOURS}];
  return out;
}

/** Two validity periods share at least one day ('' = open-ended). */
function periodsOverlap(a, b) {
  const aFrom = a.validFrom || "0000-01-01";
  const aTo = a.validTo || "9999-12-31";
  const bFrom = b.validFrom || "0000-01-01";
  const bTo = b.validTo || "9999-12-31";
  return aFrom <= bTo && bFrom <= aTo;
}

/** "Andrea already teaches Kelas A on Monday 16:00–17:30." (or the room is
 * taken). Owner 2026-11-23: back-to-back classes are fine; a clash that only
 * comes from the admin's minimum gap ([gap] > 0) says so. */
function taken(code, who, whoId, name, on, onId, o, gap) {
  const time = `${clock(o.startMinutes)}–${clock(o.endMinutes)}`;
  const verb = code === "room" ? ["is taken by", "dipakai"] : ["already teaches", "sudah mengajar"];
  return {code,
    text: `${who} ${verb[0]} ${name || "a class"} on ${on} ${time}` +
      `${gap ? ` (${gap} minutes are needed between classes)` : ""}.`,
    textId: `${whoId} ${verb[1]} ${name || "kelas lain"} pada ${onId} ${time}` +
      `${gap ? ` (perlu jeda ${gap} menit antar kelas)` : ""}.`};
}

function unavailable(who, whoId, on, onId, s) {
  const time = `${clock(s.startMinutes)}–${clock(s.endMinutes)}`;
  return {code: "availability", text: `${who} is not available on ${on} ${time}.`,
    textId: `${whoId} tidak bersedia mengajar pada ${onId} ${time}.`};
}

/**
 * A session that is not where the weekly timetable puts it: a one-off, one
 * the admin moved, one a substitute teaches, one that kept its old time
 * because students had booked it. The weekly check looks at these one by one;
 * the others are covered by their schedule.
 */
function offTimetable(x) {
  return x.status !== "cancelled" &&
    (!x.scheduleId || x.moved === true || Boolean(x.substituteFor) || x.scheduleChanged === true);
}

/**
 * The clashes of a schedule: the teacher's other schedules and one-off
 * sessions, and the room's. Each reason names the clashing class and time.
 * @param {Object} s the schedule being saved (with `id` when editing)
 * @param {Object} ctx {teacherName, teacherSchedules, roomSchedules,
 *   teacherSessions, roomSessions, availability, gapMinutes}
 * @return {Array<{code, text, textId}>}
 */
function conflicts(s, ctx) {
  const out = [];
  const gap = ctx.gapMinutes === undefined ? DEFAULTS.minGapMinutes : ctx.gapMinutes;
  const day = WEEKDAY_NAMES[s.weekday] || "";
  const dayId = WEEKDAY_NAMES_ID[s.weekday] || "";
  const who = ctx.teacherName || "The teacher";
  const whoId = ctx.teacherName || "Guru ini";
  const avail = (ctx.availability || {})[String(s.weekday)];
  if (ctx.availability && !insideAvailability(avail, s.startMinutes, s.endMinutes)) {
    out.push(unavailable(who, whoId, day, dayId, s));
  }
  const live = (x) => x.active !== false && x.id !== s.id;
  const busy = (code, o, name, on, onId) =>
    out.push(taken(code, code === "room" ? s.room : who, code === "room" ? s.room : whoId,
        name, on, onId, o, overlaps(o, s, 0) ? 0 : gap));
  for (const o of (ctx.teacherSchedules || []).filter(live)) {
    if (o.weekday === s.weekday && periodsOverlap(o, s) && overlaps(o, s, gap)) {
      busy("teacher", o, o.className, day, dayId);
    }
  }
  for (const o of (ctx.roomSchedules || []).filter(live)) {
    if (o.weekday === s.weekday && periodsOverlap(o, s) && overlaps(o, s, gap)) {
      busy("room", o, o.className, day, dayId);
    }
  }
  const inPeriod = (date) => (!s.validFrom || date >= s.validFrom) &&
    (!s.validTo || date <= s.validTo);
  for (const x of (ctx.teacherSessions || [])) {
    if (x.scheduleId && x.scheduleId === s.id) continue;
    if (weekdayOf(x.sessionDate) === s.weekday && inPeriod(x.sessionDate) &&
        overlaps(x, s, gap)) {
      busy("teacher", x, x.sessionTitle, dateLabel(x.sessionDate), dateLabel(x.sessionDate, true));
    }
  }
  for (const x of (ctx.roomSessions || [])) {
    if (x.scheduleId && x.scheduleId === s.id) continue;
    if (weekdayOf(x.sessionDate) === s.weekday && inPeriod(x.sessionDate) &&
        overlaps(x, s, gap)) {
      busy("room", x, x.sessionTitle, dateLabel(x.sessionDate), dateLabel(x.sessionDate, true));
    }
  }
  return out;
}

/** The active schedules that meet on [date], by weekday and period. */
function schedulesOn(schedules, date) {
  return (schedules || []).filter((x) => x.active !== false && sessionDates(x, date, 1).length > 0);
}

/**
 * 2026-12-25: the clashes of ONE class on ONE date (a one-off, a moved class,
 * a substitute). It looks at the real sessions of that date, plus the weekly
 * schedules that meet that day and have no session document yet: a class
 * that was moved, given to a substitute or cancelled has its document, so it
 * no longer counts at its old place.
 * @param {Object} s {id: the session itself or '', date, startMinutes,
 *   endMinutes, room ('' = not checked), teachers: [{id, name, availability}]}
 *   (availability null = not checked)
 * @param {Object} ctx {sessions: of that date, schedules, existingIds: a Set of
 *   the session ids that exist, daysOff: a Set of the teachers off that day,
 *   day: {name, closed}, gapMinutes}
 * @return {Array<{code, text, textId}>} closed, day_off, availability,
 *   teacher, room
 */
function dateConflicts(s, ctx) {
  const out = [];
  const gap = Number(ctx.gapMinutes) || 0;
  const on = dateLabel(s.date);
  const onId = dateLabel(s.date, true);
  if (ctx.day && ctx.day.closed) {
    const why = ctx.day.name && ctx.day.name !== NO_REASON ? ` (${ctx.day.name})` : "";
    out.push({code: "closed", text: `The centre is closed on ${on}${why}.`,
      textId: `Pusat belajar tutup pada ${onId}${why}.`});
  }
  const existing = ctx.existingIds || new Set();
  const others = [
    ...(ctx.sessions || []).filter((x) => x.id !== s.id && x.status !== "cancelled"),
    ...schedulesOn(ctx.schedules, s.date)
        .filter((x) => !existing.has(sessionIdFor(x.id, s.date)))
        .map((x) => ({...x, sessionTitle: x.className})),
  ].filter((x) => overlaps(x, s, gap));
  const busy = (code, x, who, whoId) => out.push(taken(code, who, whoId, x.sessionTitle, on, onId, x,
      overlaps(x, s, 0) ? 0 : gap));
  for (const t of s.teachers || []) {
    const who = t.name || "The teacher";
    const whoId = t.name || "Guru ini";
    if (ctx.daysOff && ctx.daysOff.has(t.id)) {
      out.push({code: "day_off", text: `${who} has a day off on ${on}.`,
        textId: `${whoId} libur pada ${onId}.`});
    }
    if (t.availability && !insideAvailability(t.availability[String(weekdayOf(s.date))],
        s.startMinutes, s.endMinutes)) {
      out.push(unavailable(who, whoId, on, onId, s));
    }
    for (const x of others) if (teachersOf(x).includes(t.id)) busy("teacher", x, who, whoId);
  }
  if (s.room) {
    for (const x of others) if (roomKey(x.room) === roomKey(s.room)) busy("room", x, s.room, s.room);
  }
  return out;
}

/**
 * Whether the moved class [x] IS the class of schedule [s] on [date]: the class
 * was moved first and the schedule after, to the same time. Its own day is
 * then no longer a day of the schedule, and it lies less than a week away. A
 * class moved from a day the schedule still meets is one more class on
 * [date], so the ordinary one is made too (2026-12-27).
 */
function standsInFor(x, s, date) {
  const from = (x.movedFrom || {}).date || "";
  if (x.moved !== true || x.sessionDate !== date || !from || !overlaps(x, s, 0)) return false;
  const days = Math.abs(Date.parse(`${date}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / DAY_MS;
  return days < 7 && !sessionDates(s, from, 1).length;
}

/**
 * The day of schedule [s] that moved class [x] is the class of, or ''. Written
 * on the class (`standsFor`) once it is so: it stays that day's class when it
 * is moved on, when the schedule's time changes and when it is cancelled.
 */
function dayStoodFor(x, s) {
  if (x.scheduleId !== s.id || x.moved !== true) return "";
  if (x.standsFor && sessionDates(s, x.standsFor, 1).length) return x.standsFor;
  const date = String(x.sessionDate || "");
  // Cancelled with its whole day: it comes back when that day opens.
  const there = x.status !== "cancelled" || x.cancelReason === "day_closed";
  return there && sessionDates(s, date, 1).length && standsInFor(x, s, date) ? date : "";
}

/**
 * Whether one of these [sessions] is schedule [s]'s class of [date], so the
 * ordinary one is not made and takes no place; not one that only went because
 * the schedule was changed or switched off.
 */
function stoodInFor(sessions, s, date) {
  return (sessions || []).some((x) => dayStoodFor(x, s) === date &&
    !(x.status === "cancelled" && ["schedule_changed", "schedule_off"].includes(x.cancelReason)));
}

/**
 * Why a booked student cannot come along when a class moves, or null.
 * @param {Object} to {sessionDate, startMinutes, endMinutes}
 * @param {Object|null} term the voucher the booking draws from
 * @param {Array} booked the student's other bookings (same shape as [to])
 */
function cannotComeAlong(to, term, booked) {
  if (term && term.deadlineDate && term.deadlineDate < to.sessionDate) return "expired";
  return (booked || []).some((b) => b.sessionDate === to.sessionDate && overlaps(b, to, 0)) ?
    "overlap" : null;
}

/** The warning of a weekly schedule about the teacher's coming days off. */
function daysOffWarnings(s, name, dates, today) {
  const hit = [...new Set(dates || [])].filter((d) => d >= today && sessionDates(s, d, 1).length > 0)
      .sort();
  if (!hit.length) return [];
  return [{code: "day_off", dates: hit,
    text: `${name || "The teacher"} has a day off on ` +
      `${hit.map((d) => dateLabel(d)).join(", ")}. Those classes will need a substitute.`,
    textId: `${name || "Guru ini"} libur pada ` +
      `${hit.map((d) => dateLabel(d, true)).join(", ")}. Kelas itu perlu guru pengganti.`}];
}

/**
 * What the teachers are told when a schedule is saved (or deleted: [after]
 * null): new for you, changed (day, time, room, teachers), no longer yours.
 * One notice per teacher; nothing when none of these changed.
 * @param {Object|null} before the schedule as it was (null = new)
 * @param {Object|null} after {className, weekday, startMinutes, endMinutes,
 *   room, teacherId, teacherName, coTeacherIds, coTeacherNames, validFrom, active}
 * @return {Array<{userId, title, titleId, body, bodyId}>}
 */
function scheduleNotices(before, after) {
  const was = before && before.active !== false ? before : null;
  const now = after && after.active !== false ? after : null;
  const old = was ? teachersOf(was) : [];
  const cur = now ? teachersOf(now) : [];
  const names = (x) => [x.teacherName, ...(x.coTeacherNames || [])].filter(Boolean).join(", ");
  const sameTeachers = JSON.stringify(old) === JSON.stringify(cur);
  const place = (x, id) => `${(id ? WEEKDAY_NAMES_ID : WEEKDAY_NAMES)[x.weekday] || ""} ` +
    `${clock(x.startMinutes)}–${clock(x.endMinutes)}${x.room ? `, ${x.room}` : ""}`;
  const full = (x, id) => `${place(x, id)}${sameTeachers ? "" : ` (${names(x)})`}`;
  const changed = was && now && (!sameTeachers ||
    ["weekday", "startMinutes", "endMinutes", "room"].some((k) => was[k] !== now[k]));
  const out = [];
  for (const userId of new Set([...cur, ...old])) {
    if (!old.includes(userId)) {
      const from = now.validFrom ? [` from ${dateLabel(now.validFrom)}`,
        ` mulai ${dateLabel(now.validFrom, true)}`] : ["", ""];
      out.push({userId, title: "New class for you", titleId: "Kelas baru untuk Anda",
        body: `${now.className}: every ${place(now)}${from[0]}.`,
        bodyId: `${now.className}: setiap ${place(now, true)}${from[1]}.`});
    } else if (!cur.includes(userId)) {
      out.push({userId, title: "No longer your class", titleId: "Bukan kelas Anda lagi",
        body: `${was.className} (${place(was)}) is no longer on your timetable.`,
        bodyId: `${was.className} (${place(was, true)}) tidak ada lagi di jadwal Anda.`});
    } else if (changed) {
      out.push({userId, title: "Your class changed", titleId: "Kelas Anda berubah",
        body: `${now.className}: was ${full(was)}, now ${full(now)}.`,
        bodyId: `${now.className}: dulu ${full(was, true)}, sekarang ${full(now, true)}.`});
    }
  }
  return out;
}

/** Teaching hours per week of a set of active schedules. */
function weeklyHours(schedules) {
  const mins = (schedules || []).filter((x) => x.active !== false)
      .reduce((sum, x) => sum + Math.max(0, x.endMinutes - x.startMinutes), 0);
  return Math.round((mins / 60) * 10) / 10;
}

/**
 * The first [limit] free windows of [length] minutes for a teacher: inside
 * the availability, clear of the teacher's (and the room's) classes with the
 * gap; [weekday] first, then the other weekdays. 30-minute steps.
 * @param {Object} availability {"1": [{startMinutes, endMinutes}], ...}
 * @param {Array} busy schedules {weekday, startMinutes, endMinutes}
 */
function suggestFreeSlots(availability, busy, weekday, length, gapMinutes = 15, limit = 5) {
  const out = [];
  const days = [weekday, ...[1, 2, 3, 4, 5, 6, 7].filter((d) => d !== weekday)];
  for (const d of days) {
    for (const w of (availability || {})[String(d)] || []) {
      for (let t = Number(w.startMinutes); t + length <= Number(w.endMinutes); t += 30) {
        const slot = {weekday: d, startMinutes: t, endMinutes: t + length};
        const clash = (busy || []).some((b) => b.active !== false && b.weekday === d &&
          overlaps(b, slot, gapMinutes));
        if (!clash) out.push(slot);
        if (out.length >= limit) return out;
      }
    }
  }
  return out;
}

/** The days a schedule meets from [fromDate] for [days] days, in its period. */
function sessionDates(s, fromDate, days = 14) {
  const out = [];
  for (let i = 0; i < days; i++) {
    const d = addDays(fromDate, i);
    if (weekdayOf(d) !== s.weekday) continue;
    if (s.validFrom && d < s.validFrom) continue;
    if (s.validTo && d > s.validTo) continue;
    out.push(d);
  }
  return out;
}

/** The deterministic id of a generated session. */
function sessionIdFor(scheduleId, date) {
  return `${scheduleId}_${date.replace(/-/g, "")}`;
}

/** Students find and book the class: the switch of a one-off class is on. */
function onBookingList(session) {
  return session.generated === true && session.isOpen !== false;
}

/**
 * Why a student cannot book a session, or null.
 * @param {Object} session {status, sessionDate, startMinutes, endMinutes,
 *   bookedCount, capacity, level}
 * @param {Object|null} term the student's active term {status,
 *   sessionsRemaining, sessionsBooked, deadlineDate}
 * @param {Array} booked the student's other booked sessions (same shape)
 * @param {number} nowMs
 * @param {Object} opts {studentLevel, maxDate, onList: only a class on the
 *   students' booking list (their own booking, the waiting list)}
 * @return {string|null} full, no_sessions, expired, overlap, too_late,
 *   too_early, needs_teacher, level, closed
 *
 * Owner 2026-11-23: a late student may still join a class that is going
 * on; booking closes when the class ends.
 */
function bookingRefusal(session, term, booked, nowMs, opts = {}) {
  const st = session.status || "scheduled";
  if (st === "needs_teacher") return "needs_teacher";
  if ((st !== "scheduled" && st !== "ongoing") || session.isConcluded === true) return "closed";
  if (opts.onList && !onBookingList(session)) return "closed";
  if (startMs(session.sessionDate, session.endMinutes) <= nowMs) return "too_late";
  // Owner 2026-12-04: students book only today's and tomorrow's classes.
  if (opts.maxDate && String(session.sessionDate || "") > opts.maxDate) return "too_early";
  if (session.level && opts.studentLevel && session.level !== opts.studentLevel) return "level";
  if ((Number(session.bookedCount) || 0) >= (Number(session.capacity) || 0)) return "full";
  if (!term) return "no_sessions";
  const today = jakartaDate(nowMs);
  if (term.status === "expired" || (term.deadlineDate && term.deadlineDate < session.sessionDate) ||
      (term.deadlineDate && term.deadlineDate < today)) {
    return "expired";
  }
  if ((Number(term.sessionsRemaining) || 0) - (Number(term.sessionsBooked) || 0) <= 0) {
    return "no_sessions";
  }
  for (const b of booked || []) {
    if (b.sessionDate === session.sessionDate && overlaps(b, session, 0)) return "overlap";
  }
  return null;
}

/**
 * Owner 2026-12-04: the last day a student may book themself (or a parent
 * for them): tomorrow in Jakarta. A Monday class opens on Sunday.
 */
function bookingMaxDate(nowMs) {
  return addDays(jakartaDate(nowMs), 1);
}

/**
 * Owner 2026-11-24: may the student join the waiting list of a full class?
 * Everything a booking checks except the free seat, before the class
 * starts; a class with a free seat says "not_full" (book it instead).
 */
function waitlistRefusal(session, term, booked, nowMs, opts = {}) {
  if (startMs(session.sessionDate, session.startMinutes) <= nowMs) return "too_late";
  const full = (Number(session.bookedCount) || 0) >= (Number(session.capacity) || 0);
  const r = bookingRefusal({...session, capacity: Number.MAX_SAFE_INTEGER}, term, booked, nowMs,
      {...opts, onList: true});
  if (r) return r;
  return full ? null : "not_full";
}

/**
 * The term a booking draws from: active, not past its deadline, with a
 * free session; the one ending first.
 */
function termForBooking(terms, sessionDate) {
  return (terms || [])
      .filter((t) => (t.status || "active") === "active")
      .filter((t) => !t.deadlineDate || t.deadlineDate >= sessionDate)
      .filter((t) => (Number(t.sessionsRemaining) || 0) - (Number(t.sessionsBooked) || 0) > 0)
      .sort((a, b) => String(a.deadlineDate || "9").localeCompare(String(b.deadlineDate || "9")))[0] ||
    null;
}

module.exports = {
  DEFAULTS,
  WEEKDAY_NAMES,
  NO_REASON,
  dateLabel,
  dayTexts,
  jakartaDate,
  weekdayOf,
  addDays,
  clock,
  startMs,
  overlaps,
  MAX_CAPACITY,
  roomKey,
  roomName,
  cleanCoTeachers,
  teachersOf,
  openAllWeek,
  insideAvailability,
  validate,
  periodsOverlap,
  conflicts,
  levelReasons,
  offTimetable,
  schedulesOn,
  dateConflicts,
  standsInFor,
  dayStoodFor,
  stoodInFor,
  cannotComeAlong,
  daysOffWarnings,
  scheduleNotices,
  weeklyHours,
  suggestFreeSlots,
  sessionDates,
  sessionIdFor,
  onBookingList,
  bookingRefusal,
  bookingMaxDate,
  waitlistRefusal,
  termForBooking,
};
