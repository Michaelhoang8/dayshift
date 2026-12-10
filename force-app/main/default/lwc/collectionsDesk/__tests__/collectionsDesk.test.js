import { createElement } from "lwc";
import CollectionsDesk, { rulerPosition, heat } from "c/collectionsDesk";
import getQueue from "@salesforce/apex/CollectionsDeskController.getQueue";
import getSummary from "@salesforce/apex/CollectionsDeskController.getSummary";
import logPromise from "@salesforce/apex/CollectionsDeskController.logPromise";

jest.mock(
  "@salesforce/apex/CollectionsDeskController.getQueue",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock(
  "@salesforce/apex/CollectionsDeskController.getSummary",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);
jest.mock("@salesforce/apex/CollectionsDeskController.logPromise", () => ({ default: jest.fn() }), { virtual: true });

const LOANS = [
  {
    Id: "a01000000000001", Name: "CU10000417", Member__r: { Name: "Hana Okafor" }, Product__c: "AUT", Status__c: "A",
    Bucket__c: "D90", Balance__c: 18250.5, Past_Due__c: 2210.4, Days_Past_Due__c: 104, Next_Due__c: "2026-12-05",
    Last_Payment_Date__c: "2026-08-14", Last_Payment_Amount__c: 210, Priority__c: 91,
    Promises__r: [{ Id: "a02000000000001", Amount__c: 500, Due_Date__c: "2026-12-12", Status__c: "Open" }]
  },
  {
    Id: "a01000000000002", Name: "CU10000088", Member__r: { Name: "Liam Tremblay" }, Product__c: "PER", Status__c: "A",
    Bucket__c: "D01", Balance__c: 3100, Past_Due__c: 95, Days_Past_Due__c: 1, Next_Due__c: "2026-12-20",
    Last_Payment_Date__c: null, Last_Payment_Amount__c: 0, Priority__c: 12
  }
];
const SUMMARY = {
  asOf: "2026-11-30",
  loansByBucket: { D01: 1308, D30: 94, D60: 84, D90: 85 },
  pastDueByBucket: { D01: 401200.5, D30: 61000, D60: 98000.25, D90: 240100 },
  openPromises: 3, promisedAmount: 1450, keptThisMonth: 2, brokenThisMonth: 1
};

const flush = () => new Promise((r) => setTimeout(r, 0));

function mount() {
  const el = createElement("c-collections-desk", { is: CollectionsDesk });
  document.body.appendChild(el);
  return el;
}

afterEach(() => {
  while (document.body.firstChild) document.body.removeChild(document.body.firstChild);
  jest.clearAllMocks();
});

describe("ruler maths", () => {
  it("places days past due on a 0 to 120 day ruler", () => {
    expect(rulerPosition(0)).toBe(0);
    expect(rulerPosition(30)).toBe(25);
    expect(rulerPosition(90)).toBe(75);
    expect(rulerPosition(400)).toBe(100);
    expect(rulerPosition(undefined)).toBe(0);
  });
  it("warms up as the loan gets later", () => {
    expect([5, 30, 60, 90].map(heat)).toEqual(["fresh", "amber", "warm", "hot"]);
  });
});

describe("c-collections-desk", () => {
  it("shows the summary bar and the queue worst first", async () => {
    const el = mount();
    getSummary.emit(SUMMARY);
    getQueue.emit(LOANS);
    await flush();

    const segments = el.shadowRoot.querySelectorAll(".segment");
    expect(segments).toHaveLength(4);
    expect(segments[3].getAttribute("aria-label")).toBe("90 days and over: 85 loans, $240,100 past due");
    expect(el.shadowRoot.querySelector(".total").textContent).toContain("1571");

    const rows = el.shadowRoot.querySelectorAll(".row");
    expect(rows).toHaveLength(2);
    expect(rows[0].querySelector(".member").textContent).toBe("Hana Okafor");
    expect(rows[0].querySelector(".marker").style.left).toBe("86.7%");
    expect(rows[0].querySelector(".marker").className).toContain("marker-hot");
    expect(rows[0].querySelector(".promise").textContent).toBe("Promised: $500.00 by Dec 12");
    expect(rows[1].querySelector(".marker-label").textContent).toBe("1 day late");
    expect(rows[1].querySelector(".detail").textContent).toContain("No payment on record");
  });

  it("filters by bucket when a segment is pressed, and again to clear", async () => {
    const el = mount();
    getSummary.emit(SUMMARY);
    getQueue.emit(LOANS);
    await flush();
    el.shadowRoot.querySelectorAll(".segment")[1].click();
    await flush();
    expect(getQueue.getLastConfig()).toEqual({ bucket: "D30", product: "", limitTo: 60 });
    expect(el.shadowRoot.querySelector(".filter-note").textContent).toBe("Showing 30 to 59 days late");
    el.shadowRoot.querySelectorAll(".segment")[1].click();
    await flush();
    expect(getQueue.getLastConfig().bucket).toBe("");
  });

  it("explains an empty queue", async () => {
    const el = mount();
    getQueue.emit([]);
    await flush();
    expect(el.shadowRoot.querySelector(".empty").textContent).toBe("Nothing is late. The queue fills from the nightly extract.");
  });

  it("shows a load error in words", async () => {
    const el = mount();
    getQueue.error({ message: "Insufficient access to Loan__c" });
    await flush();
    expect(el.shadowRoot.querySelector(".error").textContent).toBe("Insufficient access to Loan__c");
  });

  it("logs a promise from the row form", async () => {
    logPromise.mockResolvedValue("a02000000000009");
    const el = mount();
    getQueue.emit(LOANS);
    await flush();
    const toggle = el.shadowRoot.querySelector(".row lightning-button.toggle");
    toggle.click();
    await flush();
    const form = el.shadowRoot.querySelector(".form");
    expect(form).not.toBeNull();
    const [amount, date] = form.querySelectorAll("lightning-input");
    amount.reportValidity = () => true;
    date.reportValidity = () => true;
    form.querySelector("lightning-textarea").reportValidity = () => true;
    amount.dispatchEvent(new CustomEvent("change", { detail: { value: "250" } }));
    date.dispatchEvent(new CustomEvent("change", { detail: { value: "2026-12-18" } }));
    form.querySelector("lightning-textarea").dispatchEvent(new CustomEvent("change", { detail: { value: "Payday Friday" } }));
    form.querySelector("lightning-button").click();
    await flush();
    expect(logPromise).toHaveBeenCalledWith({
      loanId: "a01000000000001", amount: 250, payBy: "2026-12-18", notes: "Payday Friday"
    });
    expect(el.shadowRoot.querySelector(".form")).toBeNull();
  });

  it("keeps the form open when a field is invalid", async () => {
    const el = mount();
    getQueue.emit(LOANS);
    await flush();
    el.shadowRoot.querySelector(".row lightning-button.toggle").click();
    await flush();
    const form = el.shadowRoot.querySelector(".form");
    form.querySelectorAll("lightning-input, lightning-textarea").forEach((i) => { i.reportValidity = () => false; });
    form.querySelector("lightning-button").click();
    await flush();
    expect(logPromise).not.toHaveBeenCalled();
    expect(el.shadowRoot.querySelector(".form")).not.toBeNull();
  });
});
