"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.ADMIN_ROLES = exports.HttpsError = exports.FieldValue = exports.db = exports.auth = void 0;
exports.requireUser = requireUser;
exports.requireAdmin = requireAdmin;
exports.requiredId = requiredId;
exports.requiredString = requiredString;
exports.auditLogData = auditLogData;
exports.auditInTransaction = auditInTransaction;
const app_1 = require("firebase-admin/app");
const auth_1 = require("firebase-admin/auth");
const firestore_1 = require("firebase-admin/firestore");
Object.defineProperty(exports, "FieldValue", { enumerable: true, get: function () { return firestore_1.FieldValue; } });
const https_1 = require("firebase-functions/v2/https");
Object.defineProperty(exports, "HttpsError", { enumerable: true, get: function () { return https_1.HttpsError; } });
(0, app_1.initializeApp)();
exports.auth = (0, auth_1.getAuth)();
exports.db = (0, firestore_1.getFirestore)();
exports.ADMIN_ROLES = [
    "superAdmin",
    "contentAdmin",
    "professionalVerifier",
    "pharmacyAdmin",
    "supportAdmin",
];
function requireUser(request) {
    if (!request.auth) {
        throw new https_1.HttpsError("unauthenticated", "Sign in to continue.");
    }
    return { uid: request.auth.uid };
}
async function requireAdmin(request, allowedRoles) {
    const { uid } = requireUser(request);
    const claim = request.auth?.token.roles;
    let roles = Array.isArray(claim)
        ? claim.filter((role) => exports.ADMIN_ROLES.includes(role))
        : [];
    // Match the Firestore/Storage rules: an existing role document overrides
    // legacy claims so deactivation takes effect without waiting for token expiry.
    const adminSnapshot = await exports.db.collection("adminUsers").doc(uid).get();
    if (adminSnapshot.exists) {
        const data = adminSnapshot.data();
        const documentRoles = data.roles;
        roles = data.active === true && Array.isArray(documentRoles)
            ? documentRoles.filter((role) => exports.ADMIN_ROLES.includes(role))
            : [];
    }
    if (!allowedRoles.some((role) => roles.includes(role))) {
        throw new https_1.HttpsError("permission-denied", "Insufficient administrator role.");
    }
    return { uid, roles };
}
function requiredId(value, field) {
    if (typeof value !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(value)) {
        throw new https_1.HttpsError("invalid-argument", `${field} must be a valid identifier.`);
    }
    return value;
}
function requiredString(value, field, maxLength) {
    if (typeof value !== "string" || value.trim().length === 0) {
        throw new https_1.HttpsError("invalid-argument", `${field} is required.`);
    }
    const result = value.trim();
    if (result.length > maxLength) {
        throw new https_1.HttpsError("invalid-argument", `${field} must be at most ${maxLength} characters.`);
    }
    return result;
}
function auditLogData(actorUid, action, targetType, targetId, details = {}) {
    return {
        actorUid,
        action,
        targetType,
        targetId,
        details,
        createdAt: firestore_1.FieldValue.serverTimestamp(),
    };
}
function auditInTransaction(transaction, actorUid, action, targetType, targetId, details = {}) {
    const logRef = exports.db.collection("auditLogs").doc();
    transaction.set(logRef, auditLogData(actorUid, action, targetType, targetId, details));
}
//# sourceMappingURL=runtime.js.map