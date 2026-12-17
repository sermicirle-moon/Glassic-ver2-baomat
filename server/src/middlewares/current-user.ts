import type { Request, Response, NextFunction } from 'express';
import jwt from 'jsonwebtoken';
import { getJwtKey } from '../service/secrets.js';

interface UserPayload {
  id: number;
  userId: string;
  username: string;
  role: string;
}

export const currentUser = (req: Request, res: Response, next: NextFunction) => {
  if (!req.session?.jwt) {
    return next();
  }

  try {
    const payload = jwt.verify(req.session.jwt, getJwtKey()) as UserPayload;
    req.currentUser2 = payload as any;
  } catch (err) {
    // Token không hợp lệ hoặc sai khóa -> bỏ qua, các route bảo vệ sẽ trả 401
  }

  next();
};