const fs = require("node:fs");
const path = require("node:path");
const { test, before, after, beforeEach } = require("node:test");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const {
  collection,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} = require("firebase/firestore");
const { deleteObject, getBytes, ref, uploadBytes } = require("firebase/storage");

const projectId = "demo-relaxmet";
let environment;

function audio(overrides = {}) {
  return {
    titleBn: "শান্তি",
    titleEn: "Calm",
    descriptionBn: "",
    descriptionEn: "",
    category: "relaxation",
    durationSeconds: 60,
    audioUrl: "https://example.test/calm.mp3",
    premium: false,
    published: true,
    order: 1,
    ...overrides,
  };
}

function professional(overrides = {}) {
  return {
    nameBn: "ডা. পরীক্ষা",
    nameEn: "Dr Test",
    specialtyBn: "মনোরোগ",
    specialtyEn: "Psychiatry",
    qualificationsBn: "MBBS",
    qualificationsEn: "MBBS",
    bioBn: "",
    bioEn: "",
    photoUrl: null,
    videoUrl: null,
    consultationFeeCents: 100000,
    currency: "BDT",
    verificationStatus: "verified",
    verified: true,
    isPublic: true,
    verifiedBy: "verifier",
    verifiedAt: serverTimestamp(),
    ...overrides,
  };
}

async function seedAdmins() {
  await environment.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "adminUsers", "content-admin"), {
      active: true,
      roles: ["contentAdmin"],
    });
    await setDoc(doc(db, "adminUsers", "verifier"), {
      active: true,
      roles: ["professionalVerifier"],
    });
    await setDoc(doc(db, "adminUsers", "support-admin"), {
      active: true,
      roles: ["supportAdmin"],
    });
  });
}

function auditedCreate(uid, targetCollection, targetId, values, action = "create") {
  const db = environment.authenticatedContext(uid).firestore();
  const target = doc(db, targetCollection, targetId);
  const audit = doc(collection(db, "auditLogs"));
  const batch = writeBatch(db);
  batch.set(target, {
    ...values,
    auditId: audit.id,
    createdAt: serverTimestamp(),
    createdBy: uid,
    updatedAt: serverTimestamp(),
    updatedBy: uid,
  });
  batch.set(audit, {
    actorUid: uid,
    action,
    targetType: targetCollection,
    targetId,
    details: {},
    createdAt: serverTimestamp(),
  });
  return batch.commit();
}

before(async () => {
  environment = await initializeTestEnvironment({
    projectId,
    firestore: {
      rules: fs.readFileSync(path.resolve(__dirname, "../../firestore.rules"), "utf8"),
    },
    storage: {
      rules: fs.readFileSync(path.resolve(__dirname, "../../storage.rules"), "utf8"),
    },
  });
});

beforeEach(async () => {
  await environment.clearFirestore();
  await environment.clearStorage();
  await seedAdmins();
});

after(async () => {
  await environment.cleanup();
});

test("content admin can publish free audio with a bound audit record", async () => {
  await assertSucceeds(
    auditedCreate("content-admin", "audioContent", "calm", audio()),
  );
  const publicDb = environment.unauthenticatedContext().firestore();
  await assertSucceeds(
    getDocs(query(
      collection(publicDb, "audioContent"),
      where("published", "==", true),
      where("premium", "==", false),
    )),
  );
  await assertFails(getDocs(collection(publicDb, "audioContent")));
});

test("premium audio cannot be published through public-content rules", async () => {
  await assertFails(
    auditedCreate("content-admin", "audioContent", "premium", audio({ premium: true })),
  );
});

test("standalone or misleading audit records are rejected", async () => {
  const db = environment.authenticatedContext("content-admin").firestore();
  await assertFails(setDoc(doc(db, "auditLogs", "fabricated"), {
    actorUid: "content-admin",
    action: "create",
    targetType: "audioContent",
    targetId: "does-not-exist",
    details: {},
    createdAt: serverTimestamp(),
  }));
  await assertFails(
    auditedCreate("content-admin", "audioContent", "wrong-action", audio(), "update"),
  );
});

test("only a professional verifier can create a verified public doctor", async () => {
  await assertFails(
    auditedCreate("content-admin", "professionals", "doctor-1", professional({
      verifiedBy: "content-admin",
    })),
  );
  await assertSucceeds(
    auditedCreate("verifier", "professionals", "doctor-2", professional()),
  );
});

test("inactive role documents revoke content writes immediately", async () => {
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "adminUsers", "content-admin"), {
      active: false,
      roles: ["contentAdmin"],
    });
  });
  await assertFails(
    auditedCreate("content-admin", "audioContent", "revoked", audio()),
  );
});

test("patients cannot set price or approval fields on appointment requests", async () => {
  const db = environment.authenticatedContext("patient").firestore();
  await assertFails(setDoc(doc(db, "appointments", "request-1"), {
    userId: "patient",
    doctorId: "doctor-2",
    scheduledAt: new Date(Date.now() + 86400000),
    status: "pending",
    price: 0,
  }));
});

test("ordinary users retain profile and pending appointment access", async () => {
  const patientDb = environment.authenticatedContext("patient").firestore();
  const profile = doc(patientDb, "users", "patient");
  await assertSucceeds(setDoc(profile, {
    userId: "patient",
    displayName: "Patient",
    language: "bn",
  }));
  await assertSucceeds(getDoc(profile));

  const appointment = doc(patientDb, "appointments", "legitimate-request");
  await assertSucceeds(setDoc(appointment, {
    userId: "patient",
    doctorId: "doctor-2",
    slotId: "slot-2",
    scheduledAt: new Date(Date.now() + 86400000),
    status: "pending",
    patientNote: "Request consultation",
    createdAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(appointment));
  const otherDb = environment.authenticatedContext("other-user").firestore();
  await assertFails(getDoc(doc(otherDb, "appointments", "legitimate-request")));
  await assertFails(getDoc(doc(otherDb, "users", "patient")));
});

test("only an authorized appointment admin can change appointment status", async () => {
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "appointments", "request-2"), {
      userId: "patient",
      doctorId: "doctor-2",
      slotId: "slot-2",
      scheduledAt: new Date(Date.now() + 86400000),
      status: "pending",
      patientNote: "Initial request",
      createdAt: new Date(),
    });
  });

  const patientDb = environment.authenticatedContext("patient").firestore();
  const patientAppointment = doc(patientDb, "appointments", "request-2");
  await assertSucceeds(updateDoc(patientAppointment, {
    patientNote: "Updated contact preference",
  }));
  await assertFails(updateDoc(patientAppointment, { status: "confirmed" }));
  await assertFails(updateDoc(patientAppointment, { status: "cancelled" }));

  const adminDb = environment.authenticatedContext("support-admin").firestore();
  const adminAppointment = doc(adminDb, "appointments", "request-2");
  const audit = doc(collection(adminDb, "auditLogs"));
  const batch = writeBatch(adminDb);
  batch.update(adminAppointment, {
    status: "confirmed",
    auditId: audit.id,
    updatedAt: serverTimestamp(),
    updatedBy: "support-admin",
  });
  batch.set(audit, {
    actorUid: "support-admin",
    action: "update",
    targetType: "appointments",
    targetId: "request-2",
    details: {},
    createdAt: serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
});

test("only a professional verifier can delete verification credentials", async () => {
  const applicantStorage = environment.authenticatedContext("doctor-2").storage();
  const verifierStorage = environment.authenticatedContext("verifier").storage();
  const credentialPath = "professional-credentials/doctor-2/license.pdf";
  const bytes = new Uint8Array([0x25, 0x50, 0x44, 0x46]);
  await assertSucceeds(uploadBytes(
    ref(applicantStorage, credentialPath),
    bytes,
    { contentType: "application/pdf" },
  ));
  await assertFails(deleteObject(ref(applicantStorage, credentialPath)));
  await assertSucceeds(deleteObject(ref(verifierStorage, credentialPath)));
});

test("only authorized admins can upload public media and the public can read it", async () => {
  const adminStorage = environment.authenticatedContext("content-admin").storage();
  const userStorage = environment.authenticatedContext("ordinary").storage();
  const bytes = new Uint8Array([0xFF, 0xD8, 0xFF, 0xD9]);
  await assertSucceeds(uploadBytes(
    ref(adminStorage, "public-content/professionals/doctor-2/photo.jpg"),
    bytes,
    { contentType: "image/jpeg" },
  ));
  await assertFails(uploadBytes(
    ref(userStorage, "public-content/professionals/doctor-2/other.jpg"),
    bytes,
    { contentType: "image/jpeg" },
  ));
  const publicStorage = environment.unauthenticatedContext().storage();
  await assertSucceeds(getBytes(
    ref(publicStorage, "public-content/professionals/doctor-2/photo.jpg"),
  ));
});

test("AI configuration and usage are private and server controlled", async () => {
  const ownerDb = environment.authenticatedContext("owner").firestore();
  const otherDb = environment.authenticatedContext("other").firestore();
  const adminDb = environment.authenticatedContext("content-admin").firestore();
  await assertFails(getDoc(doc(adminDb, "aiConfig", "global")));
  await assertFails(getDoc(doc(ownerDb, "aiConfig", "global")));
  await assertFails(setDoc(doc(ownerDb, "aiConfig", "global"), {
    dailyRequestLimit: 1000,
  }));
  for (const collectionName of ["aiMetrics", "aiErrors", "aiVoiceCalls", "aiAdminState"]) {
    await assertFails(getDoc(doc(adminDb, collectionName, "global")));
    await assertFails(getDoc(doc(ownerDb, collectionName, "global")));
    await assertFails(setDoc(doc(ownerDb, collectionName, "global"), {
      totalRequests: 1000,
    }));
  }
  await assertFails(setDoc(doc(ownerDb, "aiUsage", "owner"), {
    dailyRequestLimit: 1000,
  }));
  await environment.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "aiUsage", "owner"), {
      userId: "owner",
      dailyRequests: 1,
    });
  });
  await assertSucceeds(getDoc(doc(ownerDb, "aiUsage", "owner")));
  await assertFails(getDoc(doc(otherDb, "aiUsage", "owner")));
  await assertFails(updateDoc(doc(ownerDb, "aiUsage", "owner"), {
    dailyRequests: 0,
  }));
});

test("AI conversations reject other users and client-written assistant replies", async () => {
  const ownerDb = environment.authenticatedContext("owner").firestore();
  const otherDb = environment.authenticatedContext("other").firestore();
  await assertSucceeds(setDoc(doc(ownerDb, "aiConversations", "chat-1"), {
    userId: "owner",
    createdAt: serverTimestamp(),
  }));
  await assertSucceeds(setDoc(doc(ownerDb, "aiConversations", "chat-1", "messages", "user-1"), {
    userId: "owner",
    role: "user",
    content: "Hello",
    createdAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(ownerDb, "aiConversations", "chat-1", "messages", "assistant-1"), {
    userId: "owner",
    role: "assistant",
    content: "Injected reply",
    createdAt: serverTimestamp(),
  }));
  await assertFails(getDoc(doc(otherDb, "aiConversations", "chat-1")));
  await assertFails(getDoc(doc(otherDb, "aiConversations", "chat-1", "messages", "user-1")));
});
