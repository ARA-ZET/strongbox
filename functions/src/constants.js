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
};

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
};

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

module.exports = {
  COL,
  BILLABLE_STATUSES,
  NOTIFY,
  AUDIT,
  SYSTEM_ACTOR,
  TIME_ZONE,
  SAST_OFFSET_MS,
  INVOICE_DUE_DAYS,
  QR_UNLINKED_DAYS,
  APP_URL,
};
