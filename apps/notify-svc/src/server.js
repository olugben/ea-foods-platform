const app = require("./app");
const pino = require("pino");

const logger = pino();
const PORT = process.env.PORT || 3000;

app.listen(PORT, "0.0.0.0", () => {
  logger.info({ port: PORT }, "notify-svc started");
});