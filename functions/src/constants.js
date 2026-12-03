/**
 * Names shared with the Flutter app. Keep in sync with
 * app/lib/core/constants/firestore_collections.dart and
 * app/lib/core/enums/app_enums.dart — the app parses these strings back
 * into enums.
 */

const COL = {
  users: "users",
  clients: "clients",
  storageUnits: "storageUnits",
  items: "items",
  photos: "photos",
  jobs: "jobs",
  qrCodes: "qrCodes",
  auditEvents: "auditEvents",
  notifications: "notifications",
  invoices: "invoices",
  priceLists: "priceLists",
  tenants: "tenants",
  issueReports: "issueReports",
  // Outbound email queue — sent by onMailCreated (src/mailer.js).
  mail: "mail",
  // Online payments confirmed by Paystack (src/payments.js).
  payments: "payments",
  // Formal notices of a new storage rate for items already stored
  // (src/repricing.js).
  priceNotices: "priceNotices",
};

/** StorageStatus values that are charged for (StorageStatusX.isBillable). */
const BILLABLE_STATUSES = new Set(["inTransit", "inStorage", "pendingDelivery"]);

/** NotificationType values written by these functions. */
const NOTIFY = {
  bookingReceived: "bookingReceived",
  bookingConfirmed: "bookingConfirmed",
  bookingDeclined: "bookingDeclined",
  jobScheduled: "jobScheduled",
  jobAssigned: "jobAssigned",
  jobStarted: "jobStarted",
  driverEnRoute: "driverEnRoute",
  driverArrived: "driverArrived",
  jobCompleted: "jobCompleted",
  jobCancelled: "jobCancelled",
  pickupConfirmed: "pickupConfirmed",
  deliveryCompleted: "deliveryCompleted",
  deliveryRequested: "deliveryRequested",
  unitsReceived: "unitsReceived",
  suppliesDelivered: "suppliesDelivered",
  invoiceReady: "invoiceReady",
  invoicePaid: "invoicePaid",
  qrUnlinkedAlert: "qrUnlinkedAlert",
  storageThreshold: "storageThreshold",
  issueReported: "issueReported",
  systemAlert: "systemAlert",
  // The client is asked to sign the pickup contract on their own phone /
  // the contract is signed (to the driver: the client signed; to the
  // client: their signed copy).
  contractToSign: "contractToSign",
  contractSigned: "contractSigned",
  jobRescheduled: "jobRescheduled",
  // A driver taken off a job (given to someone else, or unassigned).
  jobReassigned: "jobReassigned",
  // A pickup's items changed (amendPickup).
  pickupChanged: "pickupChanged",
  // The evening before: the client's visit, the driver's run.
  jobReminder: "jobReminder",
  invoiceOverdue: "invoiceOverdue",
  // To admins: a client paid online.
  paymentReceived: "paymentReceived",
  // To the client: a notice that the rate for items they have stored is
  // changing (src/repricing.js).
  priceChange: "priceChange",
};

/** How loudly the app shows a notification (NotificationPriority). */
const PRIORITY = { normal: "normal", high: "high" };

/** AuditAction values written by these functions. */
const AUDIT = {
  invoiceIssued: "invoiceIssued",
  invoicePaid: "invoicePaid",
  subscriptionUpdated: "subscriptionUpdated",
  userRoleChanged: "userRoleChanged",
  accountClosureRequested: "accountClosureRequested",
  accountClosureCancelled: "accountClosureCancelled",
  accountClosed: "accountClosed",
  accountRecordsPurged: "accountRecordsPurged",
  contractSigned: "contractSigned",
  priceNoticeSent: "priceNoticeSent",
};

/**
 * Days' notice a client gets before a higher storage rate applies to
 * items already stored: it starts on each item's first renewal at least
 * this many days after the notice. A lower rate starts at the next renewal.
 */
const PRICE_NOTICE_DAYS = 30;

/** actorId on audit events written by these functions. */
const SYSTEM_ACTOR = "system";

/** The business runs on SAST (UTC+2, no daylight saving). */
const TIME_ZONE = "Africa/Johannesburg";
const SAST_OFFSET_MS = 2 * 60 * 60 * 1000;

/** Days after it is issued that an invoice falls due. */
const INVOICE_DUE_DAYS = 7;

/** Unlinked QR codes older than this are flagged to admins. */
const QR_UNLINKED_DAYS = 30;

const APP_URL = "https://app.strongbox.co.za";

/**
 * Android notification channels a push is shown in. The app creates both
 * at start-up (app/lib/core/constants/notification_channels.dart — keep the
 * ids in step): "Action needed" pops up with sound, "Updates" sits in the
 * notification bar.
 */
const ANDROID_CHANNEL = { important: "action_needed", normal: "updates" };

/** The accent colour (packages/tokens/tokens.json `accent`) for the icon. */
const ACCENT = "#1D6FE0";

module.exports = {
  COL,
  BILLABLE_STATUSES,
  NOTIFY,
  PRIORITY,
  AUDIT,
  SYSTEM_ACTOR,
  TIME_ZONE,
  SAST_OFFSET_MS,
  INVOICE_DUE_DAYS,
  PRICE_NOTICE_DAYS,
  QR_UNLINKED_DAYS,
  APP_URL,
  ANDROID_CHANNEL,
  ACCENT,
};
