import { Logger } from '@nestjs/common';
import { createApp } from './bootstrap';
import { AppConfig } from './core/config';

async function main(): Promise<void> {
  const app = await createApp();
  const config = app.get(AppConfig);
  await app.listen(config.port, '0.0.0.0');
  new Logger('Main').log(`Zenzy API listening on port ${config.port} (REST under /v1, Socket.IO at /socket.io)`);
}

void main();
