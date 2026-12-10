// fuzzy.js -- subsequence matching with a score (higher is better).
// -1: no match. A match at a word start or right after the previous one
// scores more; a prefix of the whole text scores most.
.pragma library

function score(query, text) {
    if (!text)
        return -1;
    const q = query.toLowerCase();
    const t = text.toLowerCase();
    if (q.length === 0)
        return 0;
    if (t.startsWith(q))
        return 1000 - t.length;
    const word = t.indexOf(" " + q);
    if (word >= 0)
        return 800 - word;
    let s = 0;
    let last = -2;
    let at = 0;
    for (const ch of q) {
        const i = t.indexOf(ch, at);
        if (i < 0)
            return -1;
        s += i === last + 1 ? 15 : 1;
        if (i === 0 || t[i - 1] === " " || t[i - 1] === "-")
            s += 10;
        last = i;
        at = i + 1;
    }
    return s;
}

// the best score of `query` against any of `fields`
function best(query, fields) {
    let top = -1;
    for (let i = 0; i < fields.length; i++) {
        // later fields (comment, keywords) count less than the name
        const s = score(query, fields[i]);
        if (s >= 0)
            top = Math.max(top, i === 0 ? s : s / 2);
    }
    return top;
}
