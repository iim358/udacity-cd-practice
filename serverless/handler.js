exports.handler = async () => {
  return {
    statusCode: 200,
    body: JSON.stringify({
      message: "Serverless handler is healthy"
    })
  };
};
