import fs from 'fs';

const DEFAULT_JWT_KEY_FILE = '/run/secrets/jwt/JWT_KEY';

export function getJwtKey(): string {
  const keyFile = process.env.JWT_KEY_FILE || DEFAULT_JWT_KEY_FILE;

  if (fs.existsSync(keyFile)) {
    const fileValue = fs.readFileSync(keyFile, 'utf8').trim();
    if (fileValue) {
      return fileValue;
    }
  }

  if (process.env.JWT_KEY) {
    return process.env.JWT_KEY;
  }

  throw new Error('JWT_KEY is not configured (neither secret file nor env)');
}