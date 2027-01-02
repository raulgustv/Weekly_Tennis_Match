// Explicit local-only entrypoint. Does not import server.js or its cron jobs.
import dotenv from 'dotenv';
import mongoose from 'mongoose';
import express from 'express';
import { randomBytes } from 'node:crypto';

dotenv.config();
const uri = process.env.MONGO_URI_TEST?.trim();
const databaseFromUri = (value) => value?.match(/^mongodb(?:\+srv)?:\/\/[^/]+\/([^?]+)/)?.[1];
const hostFromUri = (value) => value?.match(/^mongodb(?:\+srv)?:\/\/(?:[^/@]*@)?([^/?]+)/i)?.[1]?.toLowerCase();
const db = process.env.MONGO_TEST_DB?.trim();
const production = process.env.MONGO_URI?.trim();
const productionDb = databaseFromUri(production) || 'test';
if (!uri || !hostFromUri(uri) || !db ||
    !/^[a-zA-Z0-9_-]+$/.test(db) ||
    (hostFromUri(uri) === hostFromUri(production) && db === productionDb)) {
  console.error('MOBILE TEST: set MONGO_URI_TEST and an explicit MONGO_TEST_DB different from the production database. No production fallback.');
  process.exit(1);
}
process.env.NODE_ENV = 'development';
process.env.MTC_LOCAL_TEST = '1';
process.env.JWT_SECRET = randomBytes(48).toString('hex');
// Redirect any incidental Mongo configuration to the explicit test DB.
process.env.MONGO_URI = uri.replace(/^(mongodb(?:\+srv)?:\/\/[^/]+)(?:\/[^?]*)?/, '$1/' + db);
try {
  await mongoose.connect(uri, { dbName: db, serverSelectionTimeoutMS: 10000 });
  const { default: app } = await import('./app.js');
  const local = express();
  local.get('/mobile-test', (_req, res) => res.json({ mode: 'TEST', database: mongoose.connection.name }));
  local.use(['/api/profile/picture', '/api/location/shorten'], (_req, res) =>
    res.status(403).json({ ok: false, message: 'External services are disabled in local test mode.' }));
  local.use(app);
  const server = local.listen(7000, '127.0.0.1', () =>
    console.log('MOBILE TEST: http://127.0.0.1:7000 | MongoDB: ' + mongoose.connection.name + ' | emails/push disabled'));
  server.on('error', () => { console.error('MOBILE TEST: unable to bind port 7000.'); process.exit(1); });
} catch {
  console.error('MOBILE TEST: unable to start. Verify test MongoDB credentials, database name, Atlas IP access and dependencies.');
  process.exit(1);
}
