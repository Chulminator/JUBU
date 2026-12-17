const {onDocumentWritten} = require("firebase-functions/v2/firestore");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const {initializeApp} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");
const {getMessaging} = require("firebase-admin/messaging");

initializeApp();

/**
 * Bell rows are digest_messages and digest_follows. Each new message or
 * follow rewrites that one doc, and this sends one updating lock-screen
 * banner per type. No push unless that user turned Push notifications on.
 * Pending-rating rows are ignored.
 */
exports.sendPushOnNotification = onDocumentWritten(
  "users/{userId}/notifications/{notifId}",
  async (event) => {
    const after = event.data.after;
    if (!after.exists) {
      return;
    }
    const data = after.data() || {};
    const type = data.type;
    if (type !== "message" && type !== "follow" && type !== "comment") {
      return;
    }
    if (data.read === true) {
      return;
    }

    const userId = event.params.userId;
    const userSnap = await getFirestore().collection("users").doc(userId).get();
    if (!userSnap.exists) {
      return;
    }
    const user = userSnap.data() || {};
    const token = user.fcmToken;
    if (!token) {
      console.log("No fcmToken for", userId);
      return;
    }

    if (type === "message" && user.pushMessages !== true) {
      return;
    }
    if (type === "follow" && user.pushFollows !== true) {
      return;
    }
    if (
      type === "comment" &&
      user.pushMessages !== true &&
      user.pushFollows !== true
    ) {
      return;
    }

    await getMessaging().send({
      token,
      notification: {
        title: data.title || "JUBU",
        body: data.body || "",
      },
      data: {
        type: String(type),
        actorId: String(data.actorId || ""),
        recipeId: String(data.recipeId || ""),
      },
      android: {
        priority: "high",
        collapseKey: type === "message"
          ? "jubu_messages"
          : type === "follow"
            ? "jubu_follows"
            : "jubu_comment_" + String(data.recipeId || ""),
        notification: {
          tag: type === "message"
            ? "jubu_messages"
            : type === "follow"
              ? "jubu_follows"
              : "jubu_comment_" + String(data.recipeId || ""),
        },
      },
    });
  },
);

/**
 * Account deletion marks that cook's recipes private and sets purgeAt
 * 30 days out. This deletes those documents once the time has passed.
 */
exports.purgeExpiredRecipes = onSchedule(
  {
    schedule: "every day 00:00",
    timeZone: "America/New_York",
  },
  async () => {
    const db = getFirestore();
    const now = Timestamp.now();
    let deleted = 0;
    for (;;) {
      const snap = await db
        .collection("recipes")
        .where("purgeAt", "<=", now)
        .limit(400)
        .get();
      if (snap.empty) {
        break;
      }
      const batch = db.batch();
      for (const doc of snap.docs) {
        batch.delete(doc.ref);
      }
      await batch.commit();
      deleted += snap.size;
      if (snap.size < 400) {
        break;
      }
    }
    console.log("purged recipes", deleted);
  },
);
