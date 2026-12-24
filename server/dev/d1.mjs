// A tiny stand-in for Cloudflare D1 on Node's built-in SQLite, so the worker can
// be run and tested on any PC without a Cloudflare account.
import { DatabaseSync } from "node:sqlite";
import { readFileSync } from "node:fs";

export function openDb(file = ":memory:") {
  const sql = new DatabaseSync(file);
  sql.exec(readFileSync(new URL("../schema.sql", import.meta.url), "utf8"));
  const prepare = (text, args = []) => ({
    bind: (...a) => prepare(text, a),
    first: async () => sql.prepare(text).get(...args) ?? null,
    all: async () => ({ results: sql.prepare(text).all(...args) }),
    run: async () => sql.prepare(text).run(...args),
  });
  let queue = Promise.resolve();  // like D1, one transaction at a time
  return {
    prepare,
    batch(statements) {
      const done = queue.then(() => this.transaction(statements));
      queue = done.catch(() => {});
      return done;
    },
    async transaction(statements) {
      sql.exec("BEGIN");
      try {
        const out = [];
        for (const s of statements) out.push(await s.all());
        sql.exec("COMMIT");
        return out;
      } catch (e) { sql.exec("ROLLBACK"); throw e; }
    },
  };
}
