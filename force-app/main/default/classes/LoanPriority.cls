/**
 * Orders the collections queue. A higher score is worked first.
 *
 * Days past due counts most, because the loan gets harder to bring back
 * every week. Then comes the amount past due, so larger arrears come first
 * within a bucket. Secured lending (mortgages, cars) gets a small lift.
 * Hardship arrangements are left alone while they run, and written-off loans
 * belong to recoveries, not this queue.
 */
public with sharing class LoanPriority {

    public static Integer score(Loan__c l) {
        if (l.In_Collections__c != true || l.Status__c == 'W' || l.Status__c == 'C') {
            return 0;
        }
        if (l.Status__c == 'H') {
            return 5;
        }
        Decimal dpd = l.Days_Past_Due__c == null ? 0 : l.Days_Past_Due__c;
        Decimal pastDue = l.Past_Due__c == null ? 0 : l.Past_Due__c;
        Decimal s = Math.min(dpd, 120) / 120 * 60;                                  // up to 60
        s += Math.min(Math.log10(Math.max(pastDue, 1)) / 4, 1) * 30;              // $1 to $10,000: up to 30
        if (l.Product__c == 'MTG' || l.Product__c == 'AUT') {
            s += 6;
        }
        if (dpd >= 100) {
            s += 4;                                                                 // write-off is close
        }
        return Integer.valueOf(Math.min(100, Math.max(1, s.round(System.RoundingMode.HALF_UP))));
    }
}
