@IsTest
private class ExtractImportServiceTest {

    @IsTest
    static void loadsMembersAndLoans() {
        String csv = DayshiftTestData.csv(new List<String>{
            DayshiftTestData.row('CU10000001', 'M1000001', 'AUT', 'A', 312.40, 34, 'D30', '20261130'),
            DayshiftTestData.row('CU10000002', 'M1000001', 'LOC', 'H', 80.00, 12, 'D01', '20261130'),
            DayshiftTestData.row('CU10000003', 'M1000002', 'MTG', 'W', 9100.00, 121, 'D90', '20261130')
        });
        Test.startTest();
        ExtractImportService.ImportResult r = ExtractImportService.importCsv(csv);
        Test.stopTest();

        Assert.areEqual(3, r.received);
        Assert.areEqual(3, r.loansCreated);
        Assert.areEqual(2, r.membersUpserted);
        Assert.areEqual(Date.newInstance(2026, 11, 30), r.businessDate);
        Loan__c l = [SELECT Member__r.Name, Member__r.Member_Id__c, Past_Due__c, Bucket__c, Next_Due__c, Priority__c
                     FROM Loan__c WHERE Loan_Id__c = 'CU10000001'];
        Assert.areEqual('Avery M1000001', l.Member__r.Name);
        Assert.areEqual(312.40, l.Past_Due__c);
        Assert.areEqual(Date.newInstance(2026, 12, 15), l.Next_Due__c);
        Assert.isTrue(l.Priority__c > 0, 'priority is set by the trigger');
    }

    @IsTest
    static void sendingTheSameFileTwiceChangesNothing() {
        String csv = DayshiftTestData.csv(new List<String>{
            DayshiftTestData.row('CU10000001', 'M1000001', 'AUT', 'A', 312.40, 34, 'D30', '20261130')
        });
        ExtractImportService.importCsv(csv);
        ExtractImportService.ImportResult again = ExtractImportService.importCsv(csv);
        Assert.areEqual(0, again.loansCreated);
        Assert.areEqual(1, again.loansUpdated);
        Assert.areEqual(0, again.cured);
        Assert.areEqual(1, [SELECT COUNT() FROM Loan__c]);
        Assert.areEqual(1, [SELECT COUNT() FROM Account]);
    }

    @IsTest
    static void loansMissingFromTheNextExtractAreCured() {
        ExtractImportService.importCsv(DayshiftTestData.csv(new List<String>{
            DayshiftTestData.row('CU10000001', 'M1000001', 'AUT', 'A', 312.40, 34, 'D30', '20261129'),
            DayshiftTestData.row('CU10000002', 'M1000002', 'PER', 'A', 90.00, 3, 'D01', '20261129')
        }));
        ExtractImportService.ImportResult r = ExtractImportService.importCsv(DayshiftTestData.csv(new List<String>{
            DayshiftTestData.row('CU10000001', 'M1000001', 'AUT', 'A', 340.00, 35, 'D30', '20261130')
        }));
        Assert.areEqual(1, r.cured);
        Loan__c cured = [SELECT In_Collections__c, Bucket__c, Past_Due__c, Cured_On__c, Priority__c
                         FROM Loan__c WHERE Loan_Id__c = 'CU10000002'];
        Assert.isFalse(cured.In_Collections__c);
        Assert.areEqual('CUR', cured.Bucket__c);
        Assert.areEqual(0, cured.Past_Due__c);
        Assert.areEqual(Date.newInstance(2026, 11, 30), cured.Cured_On__c);
        Assert.areEqual(0, cured.Priority__c);
    }

    @IsTest
    static void badRowsAreSetAsideAndTheRestLoads() {
        String csv = DayshiftTestData.csv(new List<String>{
            DayshiftTestData.row('CU10000001', 'M1000001', 'AUT', 'A', 312.40, 34, 'D30', '20261130'),
            'CU10000002,M1000002,TOO,FEW,FIELDS',
            DayshiftTestData.row('CU10000003', 'M1000003', 'PER', 'A', 12.00, 2, 'D01', '2026113X')
        });
        ExtractImportService.ImportResult r = ExtractImportService.importCsv(csv);
        Assert.areEqual(3, r.received);
        Assert.areEqual(1, r.loansCreated);
        Assert.areEqual(2, r.rejected.size());
        Assert.isTrue(r.rejected[0].startsWith('line 3'), r.rejected[0]);
    }

    @IsTest
    static void aFileWithTheWrongHeaderIsRefusedWhole() {
        try {
            ExtractImportService.importCsv('id,name\nCU1,ME\n');
            Assert.fail('expected the file to be refused');
        } catch (ExtractImportService.ExtractException e) {
            Assert.isTrue(e.getMessage().startsWith('Unexpected header'));
        }
        try {
            ExtractImportService.importCsv('');
            Assert.fail('expected the file to be refused');
        } catch (ExtractImportService.ExtractException e) {
            Assert.areEqual('The extract is empty.', e.getMessage());
        }
        Assert.areEqual(0, [SELECT COUNT() FROM Loan__c]);
    }

    @IsTest
    static void parsingHelpers() {
        Assert.isNull(ExtractImportService.toDate('00000000'));
        Assert.isNull(ExtractImportService.toMoney(' '));
        Assert.areEqual('Grace Van Der Berg', ExtractImportService.toName(' GRACE  VAN DER BERG '));
    }
}
