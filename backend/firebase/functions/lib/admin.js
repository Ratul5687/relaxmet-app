"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.recordNotification = exports.setAppSetting = exports.setSubscriptionStatus = exports.savePharmacyPartner = exports.saveMedicine = exports.reviewProfessional = exports.setAdminRoles = void 0;
const firebase_functions_1 = require("firebase-functions");
const https_1 = require("firebase-functions/v2/https");
const runtime_1 = require("./runtime");
function requiredBoolean(value, field) {
    if (typeof value !== "boolean") {
        throw new runtime_1.HttpsError("invalid-argument", `${field} must be a boolean.`);
    }
    return value;
}
function optionalString(value, field, maxLength) {
    if (value === undefined || value === null || value === "") {
        return null;
    }
    return (0, runtime_1.requiredString)(value, field, maxLength);
}
exports.setAdminRoles = (0, https_1.onCall)(async (request) => {
    const actor = await (0, runtime_1.requireAdmin)(request, ["superAdmin"]);
    const userId = (0, runtime_1.requiredId)(request.data?.userId, "userId");
    const requestedRoles = request.data?.roles;
    if (!Array.isArray(requestedRoles) ||
        !requestedRoles.every((role) => typeof role === "string" && runtime_1.ADMIN_ROLES.includes(role))) {
        throw new runtime_1.HttpsError("invalid-argument", "roles contains an unknown role.");
    }
    const roles = runtime_1.ADMIN_ROLES.filter((role) => requestedRoles.includes(role));
    let targetUser;
    try {
        targetUser = await runtime_1.auth.getUser(userId);
    }
    catch {
        throw new runtime_1.HttpsError("not-found", "The target user does not exist.");
    }
    const otherClaims = { ...(targetUser.customClaims ?? {}) };
    delete otherClaims.roles;
    const claims = roles.length > 0 ? { ...otherClaims, roles } : otherClaims;
    // The role document is authoritative for rules and callable functions.
    // Commit it and its audit record before synchronizing non-atomic Auth state.
    const adminRef = runtime_1.db.collection("adminUsers").doc(userId);
    await runtime_1.db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(adminRef);
        transaction.set(adminRef, {
            roles,
            active: roles.length > 0,
            email: targetUser.email ?? null,
            displayName: targetUser.displayName ?? null,
            createdAt: snapshot.exists
                ? snapshot.data()?.createdAt
                : runtime_1.FieldValue.serverTimestamp(),
            createdBy: snapshot.exists ? snapshot.data()?.createdBy : actor.uid,
            updatedAt: runtime_1.FieldValue.serverTimestamp(),
            updatedBy: actor.uid,
        }, { merge: true });
        (0, runtime_1.auditInTransaction)(transaction, actor.uid, "admin.roles.set", "adminUser", userId, { roles });
    });
    let claimsSynchronized = false;
    try {
        await runtime_1.auth.setCustomUserClaims(userId, Object.keys(claims).length > 0 ? claims : null);
        await runtime_1.auth.revokeRefreshTokens(userId);
        claimsSynchronized = true;
    }
    catch (error) {
        // The committed role document already grants/revokes effective access.
        firebase_functions_1.logger.error("Role document committed but Auth claim synchronization failed", {
            userId,
            error,
        });
    }
    return { success: true, claimsSynchronized };
});
exports.reviewProfessional = (0, https_1.onCall)(async (request) => {
    const actor = await (0, runtime_1.requireAdmin)(request, ["superAdmin", "professionalVerifier"]);
    const professionalId = (0, runtime_1.requiredId)(request.data?.professionalId, "professionalId");
    const decision = request.data?.decision;
    if (decision !== "verified" && decision !== "rejected") {
        throw new runtime_1.HttpsError("invalid-argument", "decision must be verified or rejected.");
    }
    const publish = request.data?.publish === true;
    const professionalRef = runtime_1.db.collection("professionals").doc(professionalId);
    await runtime_1.db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(professionalRef);
        const ownerId = snapshot.data()?.userId;
        if (!snapshot.exists || (ownerId != null && ownerId !== professionalId)) {
            throw new runtime_1.HttpsError("not-found", "Professional profile not found.");
        }
        const verified = decision === "verified";
        transaction.update(professionalRef, {
            verificationStatus: decision,
            verified,
            isPublic: verified && publish,
            verifiedBy: actor.uid,
            verifiedAt: verified ? runtime_1.FieldValue.serverTimestamp() : null,
            reviewedAt: runtime_1.FieldValue.serverTimestamp(),
            createdAt: snapshot.data()?.createdAt ?? runtime_1.FieldValue.serverTimestamp(),
            createdBy: snapshot.data()?.createdBy ?? snapshot.data()?.userId ?? actor.uid,
        });
        (0, runtime_1.auditInTransaction)(transaction, actor.uid, "professional.review", "professional", professionalId, { decision, published: verified && publish });
    });
    return { success: true };
});
exports.saveMedicine = (0, https_1.onCall)(async (request) => {
    const actor = await (0, runtime_1.requireAdmin)(request, ["superAdmin", "pharmacyAdmin"]);
    const medicineId = request.data?.medicineId
        ? (0, runtime_1.requiredId)(request.data.medicineId, "medicineId")
        : runtime_1.db.collection("medicines").doc().id;
    const pharmacyPartnerId = (0, runtime_1.requiredId)(request.data?.pharmacyPartnerId, "pharmacyPartnerId");
    const nameBn = (0, runtime_1.requiredString)(request.data?.nameBn, "nameBn", 200);
    const nameEn = optionalString(request.data?.nameEn, "nameEn", 200);
    const active = requiredBoolean(request.data?.active, "active");
    const prescriptionRequired = requiredBoolean(request.data?.prescriptionRequired, "prescriptionRequired");
    const priceCents = request.data?.priceCents;
    if (!Number.isSafeInteger(priceCents) || priceCents < 0) {
        throw new runtime_1.HttpsError("invalid-argument", "priceCents must be a non-negative safe integer.");
    }
    const currency = (0, runtime_1.requiredString)(request.data?.currency, "currency", 3);
    if (!/^[A-Z]{3}$/.test(currency)) {
        throw new runtime_1.HttpsError("invalid-argument", "currency must be a three-letter uppercase code.");
    }
    const medicineRef = runtime_1.db.collection("medicines").doc(medicineId);
    const partnerRef = runtime_1.db.collection("pharmacyPartners").doc(pharmacyPartnerId);
    await runtime_1.db.runTransaction(async (transaction) => {
        const partnerSnapshot = await transaction.get(partnerRef);
        const medicineSnapshot = await transaction.get(medicineRef);
        if (!partnerSnapshot.exists) {
            throw new runtime_1.HttpsError("not-found", "Pharmacy partner not found.");
        }
        const partner = partnerSnapshot.data();
        if (active &&
            !(partner.active === true && partner.licensed === true && partner.verified === true)) {
            throw new runtime_1.HttpsError("failed-precondition", "An active medicine requires an active, licensed, verified partner.");
        }
        transaction.set(medicineRef, {
            pharmacyPartnerId,
            nameBn,
            nameEn,
            active,
            prescriptionRequired,
            priceCents,
            currency,
            createdAt: medicineSnapshot.exists
                ? medicineSnapshot.data()?.createdAt
                : runtime_1.FieldValue.serverTimestamp(),
            createdBy: medicineSnapshot.exists
                ? medicineSnapshot.data()?.createdBy
                : actor.uid,
            updatedAt: runtime_1.FieldValue.serverTimestamp(),
            updatedBy: actor.uid,
        });
        (0, runtime_1.auditInTransaction)(transaction, actor.uid, "medicine.save", "medicine", medicineId, { active, pharmacyPartnerId, prescriptionRequired });
    });
    return { medicineId };
});
exports.savePharmacyPartner = (0, https_1.onCall)(async (request) => {
    const actor = await (0, runtime_1.requireAdmin)(request, ["superAdmin", "pharmacyAdmin"]);
    const partnerId = request.data?.partnerId
        ? (0, runtime_1.requiredId)(request.data.partnerId, "partnerId")
        : runtime_1.db.collection("pharmacyPartners").doc().id;
    const nameBn = (0, runtime_1.requiredString)(request.data?.nameBn, "nameBn", 200);
    const licenseNumber = (0, runtime_1.requiredString)(request.data?.licenseNumber, "licenseNumber", 120);
    const licensed = requiredBoolean(request.data?.licensed, "licensed");
    const verified = requiredBoolean(request.data?.verified, "verified");
    const active = requiredBoolean(request.data?.active, "active");
    if ((verified && !licensed) || (active && !(licensed && verified))) {
        throw new runtime_1.HttpsError("invalid-argument", "Active partners must be explicitly licensed and verified.");
    }
    const partnerRef = runtime_1.db.collection("pharmacyPartners").doc(partnerId);
    await runtime_1.db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(partnerRef);
        transaction.set(partnerRef, {
            nameBn,
            licenseNumber,
            licensed,
            verified,
            active,
            verifiedBy: verified ? actor.uid : null,
            verifiedAt: verified ? runtime_1.FieldValue.serverTimestamp() : null,
            createdAt: snapshot.exists
                ? snapshot.data()?.createdAt
                : runtime_1.FieldValue.serverTimestamp(),
            createdBy: snapshot.exists ? snapshot.data()?.createdBy : actor.uid,
            updatedAt: runtime_1.FieldValue.serverTimestamp(),
            updatedBy: actor.uid,
        });
        (0, runtime_1.auditInTransaction)(transaction, actor.uid, "pharmacyPartner.save", "pharmacyPartner", partnerId, { active, licensed, verified });
    });
    return { partnerId };
});
exports.setSubscriptionStatus = (0, https_1.onCall)(async (request) => {
    const actor = await (0, runtime_1.requireAdmin)(request, ["superAdmin"]);
    const userId = (0, runtime_1.requiredId)(request.data?.userId, "userId");
    const status = request.data?.status;
    const allowedStatuses = ["free", "active", "pastDue", "cancelled", "expired"];
    if (typeof status !== "string" || !allowedStatuses.includes(status)) {
        throw new runtime_1.HttpsError("invalid-argument", "Unknown subscription status.");
    }
    const subscriptionRef = runtime_1.db.collection("subscriptions").doc(userId);
    await runtime_1.db.runTransaction(async (transaction) => {
        transaction.set(subscriptionRef, {
            userId,
            status,
            updatedAt: runtime_1.FieldValue.serverTimestamp(),
            updatedBy: actor.uid,
        });
        (0, runtime_1.auditInTransaction)(transaction, actor.uid, "subscription.status.set", "subscription", userId, { status });
    });
    return { success: true };
});
exports.setAppSetting = (0, https_1.onCall)(async (request) => {
    const actor = await (0, runtime_1.requireAdmin)(request, ["superAdmin", "contentAdmin"]);
    const settingId = (0, runtime_1.requiredId)(request.data?.settingId, "settingId");
    if (!Object.prototype.hasOwnProperty.call(request.data ?? {}, "value")) {
        throw new runtime_1.HttpsError("invalid-argument", "value is required.");
    }
    const isPublic = requiredBoolean(request.data?.isPublic, "isPublic");
    const settingRef = runtime_1.db.collection("appSettings").doc(settingId);
    await runtime_1.db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(settingRef);
        transaction.set(settingRef, {
            value: request.data.value,
            isPublic,
            createdAt: snapshot.exists
                ? snapshot.data()?.createdAt
                : runtime_1.FieldValue.serverTimestamp(),
            createdBy: snapshot.exists ? snapshot.data()?.createdBy : actor.uid,
            updatedAt: runtime_1.FieldValue.serverTimestamp(),
            updatedBy: actor.uid,
        }, { merge: true });
        (0, runtime_1.auditInTransaction)(transaction, actor.uid, "appSetting.set", "appSetting", settingId, { isPublic });
    });
    return { success: true };
});
exports.recordNotification = (0, https_1.onCall)(async (request) => {
    const actor = await (0, runtime_1.requireAdmin)(request, ["superAdmin", "contentAdmin"]);
    const topic = (0, runtime_1.requiredId)(request.data?.topic, "topic");
    const titleBn = (0, runtime_1.requiredString)(request.data?.titleBn, "titleBn", 120);
    const bodyBn = (0, runtime_1.requiredString)(request.data?.bodyBn, "bodyBn", 1000);
    const sendRef = runtime_1.db.collection("notificationSends").doc();
    await runtime_1.db.runTransaction(async (transaction) => {
        transaction.set(sendRef, {
            topic,
            titleBn,
            bodyBn,
            deliveryStatus: "recordedOnly",
            createdAt: runtime_1.FieldValue.serverTimestamp(),
            createdBy: actor.uid,
        });
        (0, runtime_1.auditInTransaction)(transaction, actor.uid, "notification.record", "notificationSend", sendRef.id, { topic, deliveryStatus: "recordedOnly" });
    });
    return { notificationId: sendRef.id, deliveryStatus: "recordedOnly" };
});
//# sourceMappingURL=admin.js.map