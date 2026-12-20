// setup and upgrade bind the database in the same transaction as the DDL.
function transactionBody(source) {
  const match = source.match(/^(?:\s*--[^\n]*\n)*\s*BEGIN;\s*([\s\S]*?)\s*COMMIT;\s*$/i);
  if (!match) throw Error('Expected SQL enclosed in BEGIN and COMMIT.');
  return match[1];
}
module.exports = { transactionBody };
