import { LightningElement, wire } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import { refreshApex } from "@salesforce/apex";
import { NavigationMixin } from "lightning/navigation";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import FONTS from "@salesforce/resourceUrl/dayshiftFonts";
import getQueue from "@salesforce/apex/CollectionsDeskController.getQueue";
import getSummary from "@salesforce/apex/CollectionsDeskController.getSummary";
import logPromise from "@salesforce/apex/CollectionsDeskController.logPromise";

const WRITE_OFF_DAY = 120;
const BUCKETS = [
  { code: "D01", label: "1 to 29 days" },
  { code: "D30", label: "30 to 59 days" },
  { code: "D60", label: "60 to 89 days" },
  { code: "D90", label: "90 days and over" }
];
const PRODUCTS = { AUT: "Auto loan", MTG: "Mortgage", PER: "Personal loan", LOC: "Line of credit" };
const money = new Intl.NumberFormat("en-CA", { style: "currency", currency: "CAD", maximumFractionDigits: 0 });
const cents = new Intl.NumberFormat("en-CA", { style: "currency", currency: "CAD" });
const shortDate = new Intl.DateTimeFormat("en-CA", { month: "short", day: "numeric", timeZone: "UTC" });
const longDate = new Intl.DateTimeFormat("en-CA", { weekday: "long", month: "long", day: "numeric", year: "numeric", timeZone: "UTC" });

/** Where a loan sits between "just missed" and write-off, as a percentage of the ruler. */
export function rulerPosition(daysPastDue) {
  const d = Math.max(0, Math.min(WRITE_OFF_DAY, Number(daysPastDue) || 0));
  return Math.round((d / WRITE_OFF_DAY) * 1000) / 10;
}

/** Colour of the marker: teal when fresh, through amber, to crimson near write-off. */
export function heat(daysPastDue) {
  const d = Number(daysPastDue) || 0;
  if (d >= 90) return "hot";
  if (d >= 60) return "warm";
  if (d >= 30) return "amber";
  return "fresh";
}

const fmtDate = (iso) => (iso ? shortDate.format(new Date(iso + "T00:00:00Z")) : null);

export default class CollectionsDesk extends NavigationMixin(LightningElement) {
  bucket = "";
  product = "";
  openRowId;
  saving = false;
  error;
  promiseAmount;
  promiseDate;
  promiseNotes;

  wiredQueue;
  wiredSummary;
  loans = [];
  summary;

  connectedCallback() {
    loadStyle(this, FONTS + "/fonts.css").catch(() => {
      /* the system font is a fine fallback */
    });
  }

  @wire(getQueue, { bucket: "$bucket", product: "$product", limitTo: 60 })
  queue(result) {
    this.wiredQueue = result;
    if (result.data) {
      this.loans = result.data;
      this.error = undefined;
    } else if (result.error) {
      this.error = this.reduceError(result.error);
    }
  }

  @wire(getSummary)
  summaryWire(result) {
    this.wiredSummary = result;
    if (result.data) this.summary = result.data;
  }

  /* ---------------------------------------------------------------- summary */
  get asOfLabel() {
    return this.summary && this.summary.asOf ? longDate.format(new Date(this.summary.asOf + "T00:00:00Z")) : "";
  }

  get totalLoans() {
    if (!this.summary) return 0;
    return BUCKETS.reduce((n, b) => n + (this.summary.loansByBucket[b.code] || 0), 0);
  }

  get totalPastDue() {
    if (!this.summary) return "";
    return money.format(BUCKETS.reduce((n, b) => n + (this.summary.pastDueByBucket[b.code] || 0), 0));
  }

  get segments() {
    const total = this.totalLoans || 1;
    return BUCKETS.map((b) => {
      const count = this.summary ? this.summary.loansByBucket[b.code] || 0 : 0;
      const pastDue = this.summary ? this.summary.pastDueByBucket[b.code] || 0 : 0;
      const selected = this.bucket === b.code;
      return {
        ...b,
        count,
        pastDue: money.format(pastDue),
        style: `flex-grow: ${Math.max(count / total, 0.06)}`,
        className: `segment segment-${b.code}` + (selected ? " is-selected" : ""),
        pressed: selected ? "true" : "false",
        ariaLabel: `${b.label}: ${count} loans, ${money.format(pastDue)} past due`
      };
    });
  }

  get promiseLine() {
    const s = this.summary;
    if (!s) return [];
    return [
      { key: "open", value: s.openPromises, text: `open promises worth ${money.format(s.promisedAmount || 0)}` },
      { key: "kept", value: s.keptThisMonth, text: "kept this month" },
      { key: "broken", value: s.brokenThisMonth, text: "broken this month" }
    ];
  }

  /* ---------------------------------------------------------------- queue */
  get rows() {
    return this.loans.map((l) => {
      const promise = l.Promises__r && l.Promises__r.length ? l.Promises__r[0] : null;
      const dpd = l.Days_Past_Due__c || 0;
      const open = this.openRowId === l.Id;
      return {
        id: l.Id,
        loanNumber: l.Name,
        member: l.Member__r ? l.Member__r.Name : "Unknown member",
        product: PRODUCTS[l.Product__c] || l.Product__c,
        priority: l.Priority__c,
        pastDue: cents.format(l.Past_Due__c || 0),
        balance: money.format(l.Balance__c || 0),
        dpd,
        dpdLabel: dpd === 1 ? "1 day late" : `${dpd} days late`,
        daysLeft: Math.max(0, WRITE_OFF_DAY - dpd),
        markerStyle: `left: ${rulerPosition(dpd)}%`,
        markerClass: `marker marker-${heat(dpd)}`,
        lastPaid: l.Last_Payment_Date__c
          ? `Last paid ${cents.format(l.Last_Payment_Amount__c || 0)} on ${fmtDate(l.Last_Payment_Date__c)}`
          : "No payment on record",
        nextDue: l.Next_Due__c ? `Next due ${fmtDate(l.Next_Due__c)}` : "",
        promise: promise
          ? {
              text: `${promise.Status__c === "Open" ? "Promised" : "Promise " + promise.Status__c.toLowerCase()}: ${cents.format(promise.Amount__c)} by ${fmtDate(promise.Due_Date__c)}`,
              className: `promise promise-${promise.Status__c.toLowerCase()}`
            }
          : null,
        open,
        rowClass: "row" + (open ? " is-open" : ""),
        toggleLabel: open ? "Cancel" : "Log a promise"
      };
    });
  }

  get hasRows() {
    return this.loans.length > 0;
  }

  get emptyMessage() {
    return this.bucket || this.product
      ? "No late loans match these filters. Clear a filter to see the rest of the queue."
      : "Nothing is late. The queue fills from the nightly extract.";
  }

  get productOptions() {
    return [{ label: "All products", value: "" }].concat(Object.entries(PRODUCTS).map(([value, label]) => ({ label, value })));
  }

  get filterNote() {
    const b = BUCKETS.find((x) => x.code === this.bucket);
    return b ? `Showing ${b.label} late` : "Showing every late loan, worst first";
  }

  get showClear() {
    return !!(this.bucket || this.product);
  }

  get minPromiseDate() {
    return new Date().toISOString().slice(0, 10);
  }

  /* ---------------------------------------------------------------- events */
  handleSegment(event) {
    const code = event.currentTarget.dataset.code;
    this.bucket = this.bucket === code ? "" : code;
  }

  handleProduct(event) {
    this.product = event.detail.value;
  }

  clearFilters() {
    this.bucket = "";
    this.product = "";
  }

  toggleRow(event) {
    const id = event.currentTarget.dataset.id;
    this.openRowId = this.openRowId === id ? undefined : id;
    this.promiseAmount = undefined;
    this.promiseDate = undefined;
    this.promiseNotes = undefined;
  }

  openLoan(event) {
    event.preventDefault();
    this[NavigationMixin.Navigate]({
      type: "standard__recordPage",
      attributes: { recordId: event.currentTarget.dataset.id, objectApiName: "Loan__c", actionName: "view" }
    });
  }

  handleField(event) {
    const name = event.target.dataset.field;
    this[name] = event.detail.value;
  }

  async savePromise(event) {
    const loanId = event.currentTarget.dataset.id;
    const inputs = [...this.template.querySelectorAll(`[data-form="${loanId}"]`)];
    const valid = inputs.reduce((ok, input) => input.reportValidity() && ok, true);
    if (!valid) return;
    this.saving = true;
    try {
      await logPromise({
        loanId,
        amount: Number(this.promiseAmount),
        payBy: this.promiseDate,
        notes: this.promiseNotes
      });
      this.dispatchEvent(new ShowToastEvent({ title: "Promise logged", message: "It will be checked against the next payment.", variant: "success" }));
      this.openRowId = undefined;
      await Promise.all([refreshApex(this.wiredQueue), refreshApex(this.wiredSummary)]);
    } catch (e) {
      this.dispatchEvent(new ShowToastEvent({ title: "Promise not logged", message: this.reduceError(e), variant: "error" }));
    } finally {
      this.saving = false;
    }
  }

  reduceError(e) {
    if (e && e.body && e.body.message) return e.body.message;
    if (e && e.message) return e.message;
    return "Something went wrong loading the queue.";
  }
}
