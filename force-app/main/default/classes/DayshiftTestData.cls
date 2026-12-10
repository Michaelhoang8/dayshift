@IsTest
public class DayshiftTestData {
    public static final String HEADER = 'loan_id,member_id,member_name,product,status,balance,past_due,days_past_due,bucket,next_due,last_payment_date,last_payment_amount,business_date';

    public static String row(String loanId, String memberId, String product, String status, Decimal pastDue,
                             Integer dpd, String bucket, String businessDate) {
        return String.join(new List<String>{
            loanId, memberId, 'AVERY ' + memberId, product, status, '5000.00', String.valueOf(pastDue.setScale(2)),
            String.valueOf(dpd), bucket, '20261215', '20261020', '250.00', businessDate
        }, ',');
    }

    public static String csv(List<String> rows) {
        return HEADER + '\n' + String.join(rows, '\n') + '\n';
    }

    public static Loan__c loan(String loanId, String bucket, Integer dpd, Decimal pastDue) {
        return new Loan__c(Name = loanId, Loan_Id__c = loanId, Product__c = 'PER', Status__c = 'A', Bucket__c = bucket,
            Days_Past_Due__c = dpd, Past_Due__c = pastDue, Balance__c = 5000, In_Collections__c = true);
    }

    /** A Standard User with the Dayshift Collector permission set, as a collector would be set up. */
    public static User collector() {
        Profile std = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        String key = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
        User u = new User(Alias = 'coll', Email = 'collector' + key + '@example.com', EmailEncodingKey = 'UTF-8',
            LastName = 'Collector', LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_CA', ProfileId = std.Id,
            TimeZoneSidKey = 'America/Edmonton', Username = 'collector' + key + '@dayshift.example');
        insert u;
        PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = 'Dayshift_Collector'];
        insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        return u;
    }
}
