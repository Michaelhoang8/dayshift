// Demo activity for a fresh org: promises to pay, as collectors would log them.
// Run after the extracts are loaded:
//   sf apex run --file scripts/apex/seed_promises.apex --target-org <alias>
// Promises already past their date are then reviewed by the real batch, which
// marks them broken and raises follow-up tasks.
List<Loan__c> queue = [
    SELECT Id, Past_Due__c FROM Loan__c
    WHERE In_Collections__c = true AND Status__c = 'A'
    ORDER BY Priority__c DESC LIMIT 60
];
List<String> said = new List<String>{
    'Paid on Friday, will send the rest with the next cheque.',
    'Lost hours at work in November. Can pay half now, half on the 15th.',
    'Thought the automatic payment was still on. Setting it up again.',
    'Car was in the shop. Will pay from Thursday\'s pay.',
    'Asked for a call back after 5 pm.',
    'Will bring a bank draft to the branch.'
};
List<Promise__c> promises = new List<Promise__c>();
for (Integer i = 0; i < queue.size(); i++) {
    Loan__c l = queue[i];
    Decimal amount = (l.Past_Due__c * (i / 3 == 0 ? 1 : 0.5)).setScale(0, System.RoundingMode.HALF_UP);
    if (amount < 25) amount = 25;
    Promise__c p = new Promise__c(Loan__c = l.Id, Amount__c = amount, Status__c = 'Open',
        Notes__c = said[Math.mod(i, said.size())]);
    if (Math.mod(i, 5) == 0) {
        p.Due_Date__c = Date.today().addDays(-1 - Math.mod(i, 3));     // date has passed
    } else if (Math.mod(i, 7) == 0) {
        p.Status__c = 'Kept';
        p.Due_Date__c = Date.today().addDays(-3);
        p.Resolved_On__c = Date.today().addDays(-4);
    } else {
        p.Due_Date__c = Date.today().addDays(1 + Math.mod(i * 3, 14)); // coming up
    }
    promises.add(p);
}
insert promises;
Database.executeBatch(new PromiseReviewBatch(), 200);
System.debug('promises logged: ' + promises.size());
