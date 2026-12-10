/**
 * Loads the nightly collections extract written by nightshift's LNXTRT step.
 *
 * The extract is a CSV of every loan that is late, in a hardship arrangement
 * or written off. Each import upserts the members (Account, by Member_Id__c)
 * and the loans (Loan__c, by Loan_Id__c). Any loan that was in collections and
 * is missing from the extract has caught up, so it is marked cured.
 *
 * Re-sending the same file changes nothing the second time.
 */
public with sharing class ExtractImportService {

    public static final List<String> EXPECTED_HEADER = new List<String>{
        'loan_id', 'member_id', 'member_name', 'product', 'status', 'balance', 'past_due',
        'days_past_due', 'bucket', 'next_due', 'last_payment_date', 'last_payment_amount', 'business_date'
    };

    public class ImportResult {
        @AuraEnabled public Date businessDate;
        @AuraEnabled public Integer received = 0;
        @AuraEnabled public Integer loansCreated = 0;
        @AuraEnabled public Integer loansUpdated = 0;
        @AuraEnabled public Integer membersUpserted = 0;
        @AuraEnabled public Integer cured = 0;
        @AuraEnabled public List<String> rejected = new List<String>();
    }

    public class ExtractException extends Exception {}

    public static ImportResult importCsv(String csv) {
        if (String.isBlank(csv)) {
            throw new ExtractException('The extract is empty.');
        }
        List<String> lines = csv.replace('\r\n', '\n').split('\n');
        List<String> header = lines[0].trim().toLowerCase().split(',');
        if (header != EXPECTED_HEADER) {
            throw new ExtractException('Unexpected header: ' + lines[0].left(200));
        }

        ImportResult result = new ImportResult();
        Map<String, Account> members = new Map<String, Account>();
        Map<String, Loan__c> loans = new Map<String, Loan__c>();
        Map<String, String> memberOfLoan = new Map<String, String>();

        for (Integer i = 1; i < lines.size(); i++) {
            String line = lines[i].trim();
            if (String.isBlank(line)) {
                continue;
            }
            result.received++;
            List<String> f = line.split(',', -1);
            if (f.size() != EXPECTED_HEADER.size()) {
                result.rejected.add('line ' + (i + 1) + ': expected 13 fields, found ' + f.size());
                continue;
            }
            try {
                Date businessDate = toDate(f[12]);
                if (result.businessDate == null) {
                    result.businessDate = businessDate;
                } else if (result.businessDate != businessDate) {
                    throw new ExtractException('more than one business date in the file');
                }
                String memberId = f[1].trim();
                members.put(memberId, new Account(Member_Id__c = memberId, Name = toName(f[2])));
                String loanId = f[0].trim();
                loans.put(loanId, new Loan__c(
                    Name = loanId,
                    Loan_Id__c = loanId,
                    Product__c = f[3].trim(),
                    Status__c = f[4].trim(),
                    Balance__c = toMoney(f[5]),
                    Past_Due__c = toMoney(f[6]),
                    Days_Past_Due__c = Integer.valueOf(f[7].trim()),
                    Bucket__c = f[8].trim(),
                    Next_Due__c = toDate(f[9]),
                    Last_Payment_Date__c = toDate(f[10]),
                    Last_Payment_Amount__c = toMoney(f[11]),
                    As_Of__c = businessDate,
                    In_Collections__c = true,
                    Cured_On__c = null
                ));
                memberOfLoan.put(loanId, memberId);
            } catch (Exception e) {
                result.rejected.add('line ' + (i + 1) + ': ' + e.getMessage());
            }
        }

        upsert members.values() Account.Member_Id__c;
        result.membersUpserted = members.size();
        for (String loanId : loans.keySet()) {
            loans.get(loanId).Member__c = members.get(memberOfLoan.get(loanId)).Id;
        }

        Set<String> existing = new Set<String>();
        for (Loan__c l : [SELECT Loan_Id__c FROM Loan__c WHERE Loan_Id__c IN :loans.keySet()]) {
            existing.add(l.Loan_Id__c);
        }
        upsert loans.values() Loan__c.Loan_Id__c;
        result.loansUpdated = existing.size();
        result.loansCreated = loans.size() - existing.size();

        if (result.businessDate != null) {
            List<Loan__c> cured = new List<Loan__c>();
            for (Loan__c l : [
                SELECT Id FROM Loan__c
                WHERE In_Collections__c = true AND Loan_Id__c NOT IN :loans.keySet()
                AND (As_Of__c = null OR As_Of__c < :result.businessDate)
            ]) {
                cured.add(new Loan__c(Id = l.Id, In_Collections__c = false, Bucket__c = 'CUR',
                    Past_Due__c = 0, Days_Past_Due__c = 0, Cured_On__c = result.businessDate,
                    As_Of__c = result.businessDate));
            }
            update cured;
            result.cured = cured.size();
        }
        return result;
    }

    @TestVisible
    static Decimal toMoney(String s) {
        return String.isBlank(s) ? null : Decimal.valueOf(s.trim()).setScale(2);
    }

    @TestVisible
    static Date toDate(String s) {
        String t = s == null ? '' : s.trim();
        if (t == '' || t == '00000000') {
            return null;
        }
        if (t.length() != 8 || !t.isNumeric()) {
            throw new ExtractException('bad date "' + t + '"');
        }
        return Date.newInstance(Integer.valueOf(t.left(4)), Integer.valueOf(t.mid(4, 2)), Integer.valueOf(t.right(2)));
    }

    @TestVisible
    static String toName(String upper) {
        List<String> parts = new List<String>();
        for (String w : upper.trim().toLowerCase().split(' ')) {
            if (w != '') {
                parts.add(w.capitalize());
            }
        }
        return String.join(parts, ' ');
    }
}
