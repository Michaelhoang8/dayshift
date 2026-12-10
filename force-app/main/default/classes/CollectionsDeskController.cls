/**
 * Data for the collections desk component.
 */
public with sharing class CollectionsDeskController {

    public class Summary {
        @AuraEnabled public Date asOf;
        @AuraEnabled public Map<String, Integer> loansByBucket = new Map<String, Integer>();
        @AuraEnabled public Map<String, Decimal> pastDueByBucket = new Map<String, Decimal>();
        @AuraEnabled public Integer openPromises = 0;
        @AuraEnabled public Decimal promisedAmount = 0;
        @AuraEnabled public Integer keptThisMonth = 0;
        @AuraEnabled public Integer brokenThisMonth = 0;
    }

    @AuraEnabled(cacheable=true)
    public static List<Loan__c> getQueue(String bucket, String product, Integer limitTo) {
        Map<String, Object> binds = new Map<String, Object>{ 'n' => limitTo == null ? 50 : Math.min(limitTo, 200) };
        String soql = 'SELECT Id, Name, Member__r.Name, Product__c, Status__c, Bucket__c, Balance__c, Past_Due__c, '
            + 'Days_Past_Due__c, Next_Due__c, Last_Payment_Date__c, Last_Payment_Amount__c, Priority__c, '
            + '(SELECT Id, Amount__c, Due_Date__c, Status__c FROM Promises__r ORDER BY CreatedDate DESC LIMIT 1) '
            + 'FROM Loan__c WHERE In_Collections__c = true AND Status__c = \'A\'';
        if (String.isNotBlank(bucket)) {
            soql += ' AND Bucket__c = :bucket';
            binds.put('bucket', bucket);
        }
        if (String.isNotBlank(product)) {
            soql += ' AND Product__c = :product';
            binds.put('product', product);
        }
        soql += ' ORDER BY Priority__c DESC, Past_Due__c DESC LIMIT :n';
        return (List<Loan__c>) Database.queryWithBinds(soql, binds, AccessLevel.USER_MODE);
    }

    @AuraEnabled(cacheable=true)
    public static Summary getSummary() {
        Summary s = new Summary();
        for (String b : new List<String>{ 'D01', 'D30', 'D60', 'D90' }) {
            s.loansByBucket.put(b, 0);
            s.pastDueByBucket.put(b, 0);
        }
        for (AggregateResult r : [
            SELECT Bucket__c bucket, COUNT(Id) n, SUM(Past_Due__c) pd, MAX(As_Of__c) asOf
            FROM Loan__c WHERE In_Collections__c = true AND Status__c = 'A'
            WITH USER_MODE GROUP BY Bucket__c
        ]) {
            String b = (String) r.get('bucket');
            if (s.loansByBucket.containsKey(b)) {
                s.loansByBucket.put(b, (Integer) r.get('n'));
                s.pastDueByBucket.put(b, (Decimal) r.get('pd'));
            }
            Date d = (Date) r.get('asOf');
            if (d != null && (s.asOf == null || d > s.asOf)) {
                s.asOf = d;
            }
        }
        Date monthStart = Date.today().toStartOfMonth();
        for (AggregateResult r : [
            SELECT Status__c st, COUNT(Id) n, SUM(Amount__c) amt FROM Promise__c
            WHERE Status__c = 'Open' OR Resolved_On__c >= :monthStart
            WITH USER_MODE GROUP BY Status__c
        ]) {
            String st = (String) r.get('st');
            Integer n = (Integer) r.get('n');
            if (st == 'Open') {
                s.openPromises = n;
                s.promisedAmount = (Decimal) r.get('amt');
            } else if (st == 'Kept') {
                s.keptThisMonth = n;
            } else if (st == 'Broken') {
                s.brokenThisMonth = n;
            }
        }
        return s;
    }

    @AuraEnabled
    public static Id logPromise(Id loanId, Decimal amount, Date payBy, String notes) {
        if (amount == null || amount <= 0) {
            throw new AuraHandledException('Enter the amount the member promised to pay.');
        }
        if (payBy != null && payBy < Date.today()) {
            throw new AuraHandledException('The pay-by date can\'t be in the past.');
        }
        Promise__c p = new Promise__c(Loan__c = loanId, Amount__c = amount, Due_Date__c = payBy,
            Notes__c = notes, Status__c = 'Open');
        insert as user p;
        return p.Id;
    }
}
