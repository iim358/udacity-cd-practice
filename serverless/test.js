const assert = require("node:assert/strict");
const { handler } = require("./handler");

async function test() {
  const response = await handler();

  assert.equal(response.statusCode, 200);

  assert.equal(
    JSON.parse(response.body).message,
    "Serverless handler is healthy"
  );

  console.log("Serverless handler test passed.");
}

test().catch(error => {
  console.error(error);
  process.exit(1);
});
