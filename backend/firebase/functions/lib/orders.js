"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.updateOrderStatus = exports.reviewPrescription = exports.createOrder = exports.registerPrescription = void 0;
const storage_1 = require("firebase-admin/storage");
const https_1 = require("firebase-functions/v2/https");
const runtime_1 = require("./runtime");
const PRESCRIPTION_MIME_TYPES = ["application/pdf", "image/jpeg", "image/png"];
const MAX_PRESCRIPTION_BYTES = 10 * 1024 * 1024;
function parseOrderItems(value) {
    if (!Array.isArray(value) || value.length === 0 || value.length > 25) {
        throw new runtime_1.HttpsError("invalid-argument", "items must contain between 1 and 25 entries.");
    }
    const medicineIds = new Set();
    return value.map((item) => {
        const medicineId = (0, runtime_1.requiredId)(item?.medicineId, "medicineId");
        const quantity = item?.quantity;
        if (!Number.isSafeInteger(quantity) || quantity < 1 || quantity > 20) {
            throw new runtime_1.HttpsError("invalid-argument", "Each quantity must be an integer between 1 and 20.");
        }
        if (medicineIds.has(medicineId)) {
            throw new runtime_1.HttpsError("invalid-argument", "Duplicate medicine entries are not allowed.");
        }
        medicineIds.add(medicineId);
        return { medicineId, quantity };
    });
}
function requiredFileName(value) {
    const fileName = (0, runtime_1.requiredString)(value, "fileName", 200);
    if (fileName === "." ||
        fileName === ".." ||
        fileName.includes("/") ||
        fileName.includes("\\") ||
        /[\x00-\x1f]/.test(fileName)) {
        throw new runtime_1.HttpsError("invalid-argument", "fileName is not valid.");
    }
    return fileName;
}
exports.registerPrescription = (0, https_1.onCall)(async (request) => {
    const { uid } = (0, runtime_1.requireUser)(request);
    const prescriptionId = (0, runtime_1.requiredId)(request.data?.prescriptionId, "prescriptionId");
    const fileName = requiredFileName(request.data?.fileName);
    const storagePath = `prescriptions/${uid}/${prescriptionId}/${fileName}`;
    const metadata = await (0, storage_1.getStorage)()
        .bucket()
        .file(storagePath)
        .getMetadata()
        .then(([fileMetadata]) => fileMetadata)
        .catch(() => {
        throw new runtime_1.HttpsError("not-found", "The uploaded prescription was not found.");
    });
    const size = Number(metadata.size);
    if (!PRESCRIPTION_MIME_TYPES.includes(metadata.contentType ?? "") ||
        !Number.isFinite(size) ||
        size <= 0 ||
        size > MAX_PRESCRIPTION_BYTES) {
        throw new runtime_1.HttpsError("failed-precondition", "The prescription file type or size is not allowed.");
    }
    const prescriptionRef = runtime_1.db.collection("prescriptions").doc(prescriptionId);
    await runtime_1.db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(prescriptionRef);
        if (snapshot.exists) {
            throw new runtime_1.HttpsError("already-exists", "This prescription has already been registered.");
        }
        transaction.create(prescriptionRef, {
            userId: uid,
            storagePath,
            contentType: metadata.contentType,
            sizeBytes: size,
            status: "uploaded",
            uploadedAt: runtime_1.FieldValue.serverTimestamp(),
            reviewedBy: null,
            reviewedAt: null,
            rejectionReason: null,
        });
    });
    return { prescriptionId, status: "uploaded" };
});
exports.createOrder = (0, https_1.onCall)(async (request) => {
    const { uid } = (0, runtime_1.requireUser)(request);
    const pharmacyPartnerId = (0, runtime_1.requiredId)(request.data?.pharmacyPartnerId, "pharmacyPartnerId");
    const items = parseOrderItems(request.data?.items);
    const prescriptionId = request.data?.prescriptionId
        ? (0, runtime_1.requiredId)(request.data.prescriptionId, "prescriptionId")
        : null;
    const orderRef = runtime_1.db.collection("orders").doc();
    const partnerRef = runtime_1.db.collection("pharmacyPartners").doc(pharmacyPartnerId);
    const prescriptionRef = prescriptionId
        ? runtime_1.db.collection("prescriptions").doc(prescriptionId)
        : null;
    return runtime_1.db.runTransaction(async (transaction) => {
        const partnerSnapshot = await transaction.get(partnerRef);
        const medicineSnapshots = [];
        for (const item of items) {
            medicineSnapshots.push(await transaction.get(runtime_1.db.collection("medicines").doc(item.medicineId)));
        }
        const prescriptionSnapshot = prescriptionRef
            ? await transaction.get(prescriptionRef)
            : null;
        if (!partnerSnapshot.exists) {
            throw new runtime_1.HttpsError("not-found", "Pharmacy partner not found.");
        }
        const partner = partnerSnapshot.data();
        if (!(partner.active === true && partner.licensed === true && partner.verified === true)) {
            throw new runtime_1.HttpsError("failed-precondition", "Orders require an active, licensed, verified pharmacy partner.");
        }
        let totalCents = 0;
        let currency = null;
        let prescriptionRequired = false;
        const orderItems = [];
        for (const [index, input] of items.entries()) {
            const snapshot = medicineSnapshots[index];
            if (!snapshot.exists) {
                throw new runtime_1.HttpsError("not-found", `Medicine ${input.medicineId} not found.`);
            }
            const medicine = snapshot.data();
            if (!medicine.active || medicine.pharmacyPartnerId !== pharmacyPartnerId) {
                throw new runtime_1.HttpsError("failed-precondition", `Medicine ${input.medicineId} is not available from this partner.`);
            }
            if (!Number.isSafeInteger(medicine.priceCents) ||
                medicine.priceCents < 0 ||
                typeof medicine.currency !== "string" ||
                !/^[A-Z]{3}$/.test(medicine.currency)) {
                throw new runtime_1.HttpsError("failed-precondition", `Medicine ${input.medicineId} has invalid catalog pricing.`);
            }
            if (currency !== null && medicine.currency !== currency) {
                throw new runtime_1.HttpsError("failed-precondition", "All medicines in an order must use the same currency.");
            }
            currency = medicine.currency;
            const lineTotal = medicine.priceCents * input.quantity;
            if (!Number.isSafeInteger(lineTotal) || !Number.isSafeInteger(totalCents + lineTotal)) {
                throw new runtime_1.HttpsError("invalid-argument", "The order total is too large.");
            }
            totalCents += lineTotal;
            prescriptionRequired ||= medicine.prescriptionRequired === true;
            orderItems.push({
                medicineId: input.medicineId,
                nameBn: medicine.nameBn,
                quantity: input.quantity,
                unitPriceCents: medicine.priceCents,
                prescriptionRequired: medicine.prescriptionRequired === true,
            });
        }
        if (prescriptionRequired && prescriptionId === null) {
            throw new runtime_1.HttpsError("failed-precondition", "An uploaded prescription is required for this order.");
        }
        if (!prescriptionRequired && prescriptionId !== null) {
            throw new runtime_1.HttpsError("invalid-argument", "A prescription is not needed for this order.");
        }
        let prescriptionStatus = "notRequired";
        let orderStatus = "pending";
        if (prescriptionRequired) {
            if (!prescriptionSnapshot?.exists) {
                throw new runtime_1.HttpsError("not-found", "Prescription not found.");
            }
            const prescription = prescriptionSnapshot.data();
            if (prescription.userId !== uid ||
                !["uploaded", "verified"].includes(prescription.status) ||
                typeof prescription.storagePath !== "string" ||
                !prescription.storagePath.startsWith(`prescriptions/${uid}/${prescriptionId}/`) ||
                prescription.storagePath.split("/").length !== 4) {
                throw new runtime_1.HttpsError("permission-denied", "The prescription is not available for this user and order.");
            }
            prescriptionStatus = prescription.status;
            orderStatus = prescription.status === "verified" ? "pending" : "pendingPrescriptionReview";
        }
        transaction.create(orderRef, {
            userId: uid,
            pharmacyPartnerId,
            items: orderItems,
            currency,
            totalCents,
            prescriptionId: prescriptionRequired ? prescriptionId : null,
            prescriptionRequired,
            prescriptionStatus,
            status: orderStatus,
            paymentStatus: "notCaptured",
            createdAt: runtime_1.FieldValue.serverTimestamp(),
            updatedAt: runtime_1.FieldValue.serverTimestamp(),
        });
        return {
            orderId: orderRef.id,
            status: orderStatus,
            prescriptionStatus,
            totalCents,
            currency,
            paymentStatus: "notCaptured",
        };
    });
});
exports.reviewPrescription = (0, https_1.onCall)(async (request) => {
    const actor = await (0, runtime_1.requireAdmin)(request, ["superAdmin", "pharmacyAdmin"]);
    const prescriptionId = (0, runtime_1.requiredId)(request.data?.prescriptionId, "prescriptionId");
    const decision = request.data?.decision;
    if (decision !== "verified" && decision !== "rejected") {
        throw new runtime_1.HttpsError("invalid-argument", "decision must be verified or rejected.");
    }
    const rejectionReason = decision === "rejected"
        ? (0, runtime_1.requiredString)(request.data?.rejectionReason, "rejectionReason", 500)
        : null;
    const prescriptionRef = runtime_1.db.collection("prescriptions").doc(prescriptionId);
    const ordersQuery = runtime_1.db
        .collection("orders")
        .where("prescriptionId", "==", prescriptionId);
    await runtime_1.db.runTransaction(async (transaction) => {
        const prescriptionSnapshot = await transaction.get(prescriptionRef);
        const ordersSnapshot = await transaction.get(ordersQuery);
        if (!prescriptionSnapshot.exists) {
            throw new runtime_1.HttpsError("not-found", "Prescription not found.");
        }
        if (prescriptionSnapshot.data()?.status !== "uploaded") {
            throw new runtime_1.HttpsError("failed-precondition", "Only an uploaded, unreviewed prescription can be reviewed.");
        }
        transaction.update(prescriptionRef, {
            status: decision,
            rejectionReason,
            reviewedBy: actor.uid,
            reviewedAt: runtime_1.FieldValue.serverTimestamp(),
        });
        let updatedOrders = 0;
        for (const order of ordersSnapshot.docs) {
            if (order.data().status === "pendingPrescriptionReview") {
                transaction.update(order.ref, {
                    status: decision === "verified" ? "pending" : "prescriptionRejected",
                    prescriptionStatus: decision,
                    updatedAt: runtime_1.FieldValue.serverTimestamp(),
                    updatedBy: actor.uid,
                });
                updatedOrders += 1;
            }
        }
        (0, runtime_1.auditInTransaction)(transaction, actor.uid, "prescription.review", "prescription", prescriptionId, { decision, updatedOrders });
    });
    return { success: true };
});
const ORDER_TRANSITIONS = {
    pending: ["processing", "cancelled"],
    pendingPrescriptionReview: ["cancelled"],
    prescriptionRejected: ["cancelled"],
    processing: ["ready", "cancelled"],
    ready: ["completed", "cancelled"],
    completed: [],
    cancelled: [],
};
exports.updateOrderStatus = (0, https_1.onCall)(async (request) => {
    const actor = await (0, runtime_1.requireAdmin)(request, ["superAdmin", "pharmacyAdmin"]);
    const orderId = (0, runtime_1.requiredId)(request.data?.orderId, "orderId");
    const targetStatus = (0, runtime_1.requiredString)(request.data?.status, "status", 40);
    const orderRef = runtime_1.db.collection("orders").doc(orderId);
    await runtime_1.db.runTransaction(async (transaction) => {
        const snapshot = await transaction.get(orderRef);
        if (!snapshot.exists) {
            throw new runtime_1.HttpsError("not-found", "Order not found.");
        }
        const order = snapshot.data();
        const allowedTargets = ORDER_TRANSITIONS[order.status] ?? [];
        if (!allowedTargets.includes(targetStatus)) {
            throw new runtime_1.HttpsError("failed-precondition", `Cannot change an order from ${order.status} to ${targetStatus}.`);
        }
        if (targetStatus !== "cancelled" &&
            order.prescriptionRequired === true &&
            order.prescriptionStatus !== "verified") {
            throw new runtime_1.HttpsError("failed-precondition", "A prescription must be verified before fulfillment.");
        }
        transaction.update(orderRef, {
            status: targetStatus,
            updatedAt: runtime_1.FieldValue.serverTimestamp(),
            updatedBy: actor.uid,
        });
        (0, runtime_1.auditInTransaction)(transaction, actor.uid, "order.status.update", "order", orderId, { previousStatus: order.status, targetStatus });
    });
    return { success: true };
});
//# sourceMappingURL=orders.js.map