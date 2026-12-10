// calc.js -- the launcher's calculator line. A small recursive-descent
// parser over + - * / % ^ and parentheses (no eval: the launcher's text
// never runs as code). Returns null when the text is not arithmetic.
.pragma library

function tokens(text) {
    const out = [];
    let i = 0;
    while (i < text.length) {
        const c = text[i];
        if (c === " ") {
            i++;
        } else if ("+-*/%^()".indexOf(c) >= 0) {
            out.push(c);
            i++;
        } else if ((c >= "0" && c <= "9") || c === "." || c === ",") {
            let j = i;
            while (j < text.length && ((text[j] >= "0" && text[j] <= "9") || text[j] === "." || text[j] === ","))
                j++;
            const n = Number(text.slice(i, j).replace(",", "."));
            if (isNaN(n))
                return null;
            out.push(n);
            i = j;
        } else {
            return null;
        }
    }
    return out;
}

function evaluate(text) {
    const t = tokens(text.trim());
    // a lone number is not a calculation
    if (t === null || t.length < 3)
        return null;
    let pos = 0;
    const peek = () => t[pos];
    const next = () => t[pos++];

    function primary() {
        const tok = next();
        if (typeof tok === "number")
            return tok;
        if (tok === "-")
            return -primary();
        if (tok === "+")
            return primary();
        if (tok === "(") {
            const v = sum();
            if (next() !== ")")
                throw "paren";
            return v;
        }
        throw "token";
    }
    function power() {
        const base = primary();
        if (peek() === "^") {
            next();
            return Math.pow(base, power());
        }
        return base;
    }
    function product() {
        let v = power();
        while (peek() === "*" || peek() === "/" || peek() === "%") {
            const op = next();
            const r = power();
            v = op === "*" ? v * r : (op === "/" ? v / r : v % r);
        }
        return v;
    }
    function sum() {
        let v = product();
        while (peek() === "+" || peek() === "-") {
            const op = next();
            const r = product();
            v = op === "+" ? v + r : v - r;
        }
        return v;
    }

    try {
        const v = sum();
        if (pos !== t.length || !isFinite(v))
            return null;
        return String(Math.round(v * 1e10) / 1e10);
    } catch (e) {
        return null;
    }
}
