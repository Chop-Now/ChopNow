/**
 * Query-string parser for Express (app.set('query parser', parseQuery)).
 *
 * Express 5's default "simple" parser turns a repeated key (?status=a&status=b) into an array.
 * Controllers read req.query.status as a string and hand it to Mongoose, so an array made a
 * filter throw (a 500) on any list endpoint that did not guard for it. Nothing in the web or
 * mobile apps sends a repeated key on purpose, so keep the LAST value of each key (the same
 * one a browser form would have submitted last). Values are always strings, never objects, so
 * "?a[$ne]=x" stays a plain key called "a[$ne]" and cannot become an operator.
 */
const querystring = require('querystring');

function parseQuery(str) {
  const parsed = querystring.parse(str);
  const out = Object.create(null);
  for (const [key, value] of Object.entries(parsed)) {
    out[key] = Array.isArray(value) ? value[value.length - 1] : value;
  }
  return out;
}

module.exports = { parseQuery };
