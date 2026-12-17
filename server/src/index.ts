import express from "express";
import 'express-async-errors';
import cookieSession from "cookie-session";
import { errorHandler, NotFoundError } from '@xen-tickets/common';
import { currentUser } from './middlewares/current-user.js';
import { getJwtKey } from './service/secrets.js';
import { prisma } from './service/prisma.js';

import { signupRouter } from "./routes/auth/signup.js";
import { signinRouter } from "./routes/auth/signin.js";
import { signoutRouter } from "./routes/auth/signout.js";
import { currentUserRouter } from "./routes/auth/current-user.js";
import { teacherManagementRouter } from "./routes/teacher-management/index.js";
import { studentManagementRouter } from "./routes/student-management/index.js";
import { classManagementRouter } from "./routes/class-management/index.js";
import { scheduleManagementRouter } from "./routes/schedule-management/index.js";

const app = express();

// Tin tưởng proxy (Nginx Ingress Controller)
app.set('trust proxy', true);

app.use(express.json());

// Cấu hình cookie-session để lưu trữ JWT
app.use(
    cookieSession({
        signed: false,
        secure: false // Hoạt động tốt cả HTTP/HTTPS và Postman
    })
);

// Middleware giải mã JWT từ session thành req.currentUser2 (ưu tiên đọc từ file secret)
app.use(currentUser);

// Đăng ký các routes auth
app.use(signupRouter);
app.use(signinRouter);
app.use(signoutRouter);
app.use(currentUserRouter);

// Đăng ký các routes quản lý
app.use(teacherManagementRouter);
app.use(studentManagementRouter);
app.use(classManagementRouter);
app.use(scheduleManagementRouter);

app.get('/api/users/health', (req, res) => {
    res.status(200).send({ status: 'ok' });
});

app.all('*', async (req, res) => {
    throw new NotFoundError();
});

app.use(errorHandler);

const start = async () => {
    if (!process.env.DATABASE_URL) {
        throw new Error('DATABASE_URL must be defined');
    }
    getJwtKey();

    try {
        await prisma.$connect();
        console.log("Đã kết nối thành công tới Database!");
        
        app.listen(3000, () => {
            console.log("Server đang lắng nghe trên port 3000!");
        });
    } catch (err) {
        console.error("Lỗi kết nối Database:", err);
        process.exit(1); 
    }
}

start();
