// Player name rules. Names are public, so they are kept short, plain and clean.

export const NAME_MIN = 3;
export const NAME_MAX = 16;

// ROT13, so the source isn't a wall of swear words. ANYWHERE matches inside a
// longer name; WORD only matches a whole word (they appear inside innocent ones).
const ANYWHERE = ("shpx fuvgurnq ohyyfuvg fuvggl ovgpu avttre avttn snttbg phag chffl cravf intvan juber fyhg ergneq " +
  "uvgyre cbea nffubyr qvpxurnq onfgneq zbgureshpx jnaxre " +
  "znqnepubq orurapubq oubfqv puhgvln tnaqh unenzv").split(" ");
const WORD = ("fuvg nff gvg gvgf phz frk encr qvpx pbpx snt xxx ubr nany puvax fcvp xvxr " +
  "anmv anmvf encvfg enaqv ybqn yhaq puhg zp op nqzva zbqrengbe bssvpvny").split(" ");

const rot13 = (s) => s.replace(/[a-z]/g, (c) => String.fromCharCode(((c.charCodeAt(0) - 84) % 26) + 97));
const anywhere = ANYWHERE.map(rot13);
const words = new Set(WORD.map(rot13));
const LEET = { 0: "o", 1: "i", 3: "e", 4: "a", 5: "s", 7: "t", 8: "b" };
const unleet = (s) => s.replace(/[0134578]/g, (c) => LEET[c]);
// "fuuuck" -> "fuck", but only for words with no double letter of their own:
// squeezing those too would turn them into parts of real names.
const squeeze = (s) => s.replace(/(.)\1+/g, "$1");
const anywhereSingle = anywhere.filter((w) => w === squeeze(w));
const INNOCENT = /scunthorpe/g;

export function nameKey(name) {
  return name.toLowerCase().replace(/[^a-z0-9]/g, "");
}

/** Returns { name } when it is fine, or { error } with a code the game explains. */
export function checkName(raw) {
  if (typeof raw !== "string") return { error: "name_invalid" };
  const name = raw.trim().replace(/ +/g, " ");
  if (name.length < NAME_MIN || name.length > NAME_MAX) return { error: "name_length" };
  if (!/^[A-Za-z0-9 _-]+$/.test(name) || !/[A-Za-z]/.test(name)) return { error: "name_invalid" };
  if (nameKey(name).length < NAME_MIN) return { error: "name_length" };
  // Long digit runs are usually phone numbers.
  if (/\d{6,}/.test(name.replace(/[ _-]/g, ""))) return { error: "name_invalid" };

  const lower = name.toLowerCase();
  for (const form of [lower, unleet(lower)]) {
    const joined = form.replace(/[^a-z]/g, "").replace(/(.)\1{2,}/g, "$1$1").replace(INNOCENT, "");
    if (anywhere.some((w) => joined.includes(w))) return { error: "name_blocked" };
    const single = squeeze(joined);
    if (anywhereSingle.some((w) => single.includes(w))) return { error: "name_blocked" };
    if (form.split(/[^a-z]+/).some((w) => words.has(w)) || words.has(joined)) return { error: "name_blocked" };
  }
  return { name };
}
