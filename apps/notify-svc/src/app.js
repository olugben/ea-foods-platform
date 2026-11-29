
const express = require("express");
const pino = require("pino");
const pinoHttp = require("pino-http");
const crypto = require("crypto");

const app = express();
const logger = pino();

app.use(
  pinoHttp({
    logger,
    genReqId: (req) =>
      req.headers["x-request-id"] || crypto.randomUUID(),
  })
);

app.get("/health", (req, res) => {
  res.status(200).json({
    status: "ok",
    service: "notify-svc",
  });
});

app.get("/notify", (req, res) => {
  req.log.info(
    {
      event: "notification_requested",
      requestId: req.id,
    },
    "Notification request received"
  );

  res.status(200).json({
    status: "accepted",
    message: "Notification request received",
    requestId: req.id,
  });
});

module.exports = app;
