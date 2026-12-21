import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import {
  FieldValue,
  Transaction,
  getFirestore,
} from "firebase-admin/firestore";
import { CallableRequest, HttpsError } from "firebase-functions/v2/https";

initializeApp();

export const auth = getAuth();
export const db = getFirestore();
export { FieldValue, HttpsError };
export type { Transaction };

export const ADMIN_ROLES = [
  "superAdmin",
  "contentAdmin",
  "professionalVerifier",
  "pharmacyAdmin",
  "supportAdmin",
] as const;

export type AdminRole = (typeof ADMIN_ROLES)[number];

export function requireUser(request: CallableRequest): { uid: string } {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in to continue.");
  }
  return { uid: request.auth.uid };
}

export async function requireAdmin(
  request: CallableRequest,
  allowedRoles: AdminRole[],
): Promise<{ uid: string; roles: AdminRole[] }> {
  const { uid } = requireUser(request);
  const claim = request.auth?.token.roles;
  let roles = Array.isArray(claim)
    ? claim.filter((role): role is AdminRole =>
        ADMIN_ROLES.includes(role as AdminRole),
      )
    : [];

  // Match the Firestore/Storage rules: an existing role document overrides
  // legacy claims so deactivation takes effect without waiting for token expiry.
  const adminSnapshot = await db.collection("adminUsers").doc(uid).get();
  if (adminSnapshot.exists) {
    const data = adminSnapshot.data()!;
    const documentRoles = data.roles;
    roles = data.active === true && Array.isArray(documentRoles)
      ? documentRoles.filter((role): role is AdminRole =>
          ADMIN_ROLES.includes(role as AdminRole),
        )
      : [];
  }

  if (!allowedRoles.some((role) => roles.includes(role))) {
    throw new HttpsError("permission-denied", "Insufficient administrator role.");
  }
  return { uid, roles };
}

export function requiredId(value: unknown, field: string): string {
  if (typeof value !== "string" || !/^[A-Za-z0-9_-]{1,128}$/.test(value)) {
    throw new HttpsError("invalid-argument", `${field} must be a valid identifier.`);
  }
  return value;
}

export function requiredString(
  value: unknown,
  field: string,
  maxLength: number,
): string {
  if (typeof value !== "string" || value.trim().length === 0) {
    throw new HttpsError("invalid-argument", `${field} is required.`);
  }
  const result = value.trim();
  if (result.length > maxLength) {
    throw new HttpsError(
      "invalid-argument",
      `${field} must be at most ${maxLength} characters.`,
    );
  }
  return result;
}

export function auditLogData(
  actorUid: string,
  action: string,
  targetType: string,
  targetId: string,
  details: Record<string, unknown> = {},
) {
  return {
    actorUid,
    action,
    targetType,
    targetId,
    details,
    createdAt: FieldValue.serverTimestamp(),
  };
}

export function auditInTransaction(
  transaction: Transaction,
  actorUid: string,
  action: string,
  targetType: string,
  targetId: string,
  details: Record<string, unknown> = {},
): void {
  const logRef = db.collection("auditLogs").doc();
  transaction.set(
    logRef,
    auditLogData(actorUid, action, targetType, targetId, details),
  );
}
