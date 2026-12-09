import { startDatabaseTunnel } from "./numie/ssh-tunnel.js";
import { createApp } from "./app.js";
import { readFileSync } from "node:fs";

const host = process.env.HOST ?? "127.0.0.1";
const port = Number.parseInt(process.env.PORT ?? "3401", 10);

if (!Number.isInteger(port) || port < 1 || port > 65535) {
  throw new Error("PORT 必须是 1 到 65535 之间的整数");
}

if(process.env.NODE_ENV==="production"&&process.env.NUMIE_SEED_DESIGN==="1")throw new Error("Design fixtures cannot be imported in production");
const seed =
  process.env.NUMIE_SEED_DESIGN === "1"
    ? JSON.parse(
        readFileSync(
          new URL("../fixtures/design.json", import.meta.url),
          "utf8",
        ),
      )
    : undefined;
if(process.env.NUMIE_TEST_INSTANCE==="1"&&process.env.MYSQL_DATABASE!=="numie_test")throw new Error("Test server must use numie_test");
const tunnel=await startDatabaseTunnel();
const server = createApp({ seed });
server.on("close",()=>tunnel?.close());

try{await server.ready;}catch(error){tunnel?.close();console.error("Database startup failed:",error.code||error.name);process.exit(1);}
server.listen(port, host, () => {
  console.log(`node-system 已启动：http://${host}:${port}`);
});

function shutdown(signal) {
  console.log(`收到 ${signal}，正在停止服务…`);
  server.close((error) => {
    if (error) {
      console.error(error);
      process.exitCode = 1;
    }
  });
}

process.once("SIGINT", shutdown);
process.once("SIGTERM", shutdown);
