"use strict";
// A small in-memory Firestore and Storage bucket for the handler tests
// (test_exercise_handlers.js, test_preview.js, test_delete_account.js): only
// what these functions use.
const assert = require("node:assert/strict");
const Module = require("node:module");

const store = new Map(); // "collection/id" -> data
class Timestamp {
  constructor(ms) {
    this.ms = ms;
  }
  toMillis() {
    return this.ms;
  }
  valueOf() { // so that queries compare it
    return this.ms;
  }
  static now() {
    return new Timestamp(Date.now());
  }
  static fromMillis(ms) {
    return new Timestamp(ms);
  }
}
const NOW = {sentinel: "now"};
const clone = (v) => {
  if (v === undefined) throw new Error("Firestore refuses undefined");
  if (v === NOW) return Timestamp.now();
  if (v instanceof Timestamp || v === null || typeof v !== "object") return v;
  if (Array.isArray(v)) return v.map(clone);
  return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, clone(x)]));
};
const GONE = {sentinel: "delete"};
/** [data] over [old], with FieldValue.delete() and increment() at the top level. */
const patched = (old, data) => {
  const out = {...old};
  for (const [k, v] of Object.entries(data)) {
    if (v === GONE) delete out[k];
    else if (v && v.sentinel === "increment") out[k] = (Number(out[k]) || 0) + v.by;
    else out[k] = clone(v);
  }
  return out;
};
const snapOf = (ref) => {
  const data = store.get(ref.path);
  return {id: ref.id, ref, exists: data !== undefined,
    data: () => (data === undefined ? undefined : clone(data)), get: (k) => (data || {})[k]};
};
const write = {
  set: (ref, data, options) => {
    const fields = options && options.mergeFields;
    if (options && options.merge === true) {
      return store.set(ref.path, patched(store.get(ref.path) || {}, data));
    }
    assert.ok(fields || !options, "only merge and mergeFields are faked");
    if (!fields) return store.set(ref.path, clone(data));
    const out = clone(store.get(ref.path) || {});
    for (const path of fields) {
      const keys = path.split(".");
      const last = keys.pop();
      let from = data;
      let to = out;
      for (const k of keys) {
        from = from[k];
        to = to[k] = to[k] || {};
      }
      to[last] = clone(from[last]);
    }
    return store.set(ref.path, out);
  },
  update: (ref, data) => {
    if (!store.has(ref.path)) throw new Error(`no document ${ref.path}`);
    store.set(ref.path, patched(store.get(ref.path), data));
  },
  delete: (ref) => store.delete(ref.path),
};
let autoId = 0;
function docRef(col, id) {
  const ref = {id, path: `${col}/${id}`, col};
  ref.collection = (sub) => db.collection(`${ref.path}/${sub}`);
  ref.get = async () => snapOf(ref);
  ref.set = async (d, o) => write.set(ref, d, o);
  ref.update = async (d) => write.update(ref, d);
  ref.delete = async () => write.delete(ref);
  ref.create = async (d) => {
    if (store.has(ref.path)) throw Object.assign(new Error("exists"), {code: 6});
    write.set(ref, d);
  };
  return ref;
}
function query(col, filters = [], max = Infinity) {
  const matches = (d) => filters.every(([f, op, v]) => op === "==" ? d[f] === v :
    op === "in" ? v.includes(d[f]) :
    op === ">" ? d[f] !== undefined && d[f] > v :
    op === ">=" ? d[f] !== undefined && d[f] >= v :
    op === "<=" ? d[f] !== undefined && d[f] <= v :
    op === "array-contains" ? (d[f] || []).includes(v) :
    (d[f] || []).some((x) => v.includes(x)));
  return {
    where: (f, op, v) => query(col, [...filters, [f, op, v]], max),
    limit: (n) => query(col, filters, n),
    orderBy: () => query(col, filters, max),
    select: () => query(col, filters, max),
    get: async () => {
      const docs = [...store.keys()].filter((k) => k.startsWith(`${col}/`) && matches(store.get(k)))
          .slice(0, max).map((k) => snapOf(docRef(col, k.slice(col.length + 1))));
      return {docs, empty: !docs.length, size: docs.length};
    },
  };
}
const db = {
  collection: (col) => ({...query(col), doc: (id = `auto${++autoId}`) => docRef(col, id),
    add: async (d) => write.set(docRef(col, `auto${++autoId}`), d)}),
  doc: (path) => docRef(...path.split("/")),
  bulkWriter: () => ({onWriteError: () => {}, close: async () => {},
    update: async (ref, data) => write.update(ref, data)}),
  getAll: async (...refs) => refs.map(snapOf),
  batch: () => {
    const jobs = [];
    const add = (name) => (...args) => jobs.push(() => write[name](...args));
    return {set: add("set"), update: add("update"), delete: add("delete"),
      commit: async () => jobs.forEach((j) => j())};
  },
  runTransaction: async (fn) => {
    const jobs = [];
    const add = (name) => (...args) => jobs.push(() => write[name](...args));
    const out = await fn({
      get: async (x) => {
        assert.equal(jobs.length, 0, "a transaction reads before it writes");
        return x.get();
      },
      set: add("set"), update: add("update"), delete: add("delete"),
    });
    jobs.forEach((j) => j());
    return out;
  },
};
const put = (path, data) => store.set(path, data);
const read = (path) => store.get(path);

const files = new Set(); // paths in the Storage bucket
const bucket = {
  file: (path) => ({exists: async () => [files.has(path)]}),
  // As the real one: with no prefix it empties the whole bucket.
  deleteFiles: async ({prefix = ""} = {}) => {
    for (const path of [...files]) if (path.startsWith(prefix)) files.delete(path);
  },
};
const listOf = (col) => [...store.entries()].filter(([k]) => k.startsWith(`${col}/`)).map(([, v]) => v);

/**
 * Makes `require("firebase-admin/…")` return this Firestore and bucket (and
 * [auth] for getAuth) until the returned function is called: require ./index in between.
 */
function installFirestore({auth} = {}) {
  const load = Module._load;
  Module._load = function(name, ...rest) {
    if (name === "firebase-admin/firestore") {
      return {getFirestore: () => db, Timestamp,
        FieldValue: {serverTimestamp: () => NOW, delete: () => GONE,
          increment: (by) => ({sentinel: "increment", by})}};
    }
    if (name === "firebase-admin/storage") return {getStorage: () => ({bucket: () => bucket})};
    if (name === "firebase-admin/app") return {initializeApp: () => {}};
    if (name === "firebase-admin/auth" && auth) return {getAuth: () => auth};
    return load.call(this, name, ...rest);
  };
  return () => {
    Module._load = load;
  };
}

module.exports = {store, files, bucket, db, Timestamp, write, put, read, listOf, installFirestore};
