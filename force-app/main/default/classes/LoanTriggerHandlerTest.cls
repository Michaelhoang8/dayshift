@IsTest
private class LoanTriggerHandlerTest {

    @IsTest
    static void priorityFollowsHowLateAndHowMuch() {
        List<Loan__c> loans = new List<Loan__c>{
            DayshiftTestData.loan('CU10000001', 'D01', 5, 40),
            DayshiftTestData.loan('CU10000002', 'D30', 40, 600),
            DayshiftTestData.loan('CU10000003', 'D90', 110, 4200)
        };
        insert loans;
        Map<String, Decimal> p = new Map<String, Decimal>();
        for (Loan__c l : [SELECT Loan_Id__c, Priority__c FROM Loan__c]) {
            p.put(l.Loan_Id__c, l.Priority__c);
        }
        Assert.isTrue(p.get('CU10000001') < p.get('CU10000002'));
        Assert.isTrue(p.get('CU10000002') < p.get('CU10000003'));
        Assert.isTrue(p.get('CU10000003') <= 100);
    }

    @IsTest
    static void hardshipAndWriteOffsLeaveTheQueue() {
        Loan__c h = DayshiftTestData.loan('CU10000004', 'D60', 70, 900);
        h.Status__c = 'H';
        Loan__c w = DayshiftTestData.loan('CU10000005', 'D90', 121, 900);
        w.Status__c = 'W';
        insert new List<Loan__c>{ h, w };
        Assert.areEqual(5, [SELECT Priority__c FROM Loan__c WHERE Id = :h.Id].Priority__c);
        Assert.areEqual(0, [SELECT Priority__c FROM Loan__c WHERE Id = :w.Id].Priority__c);
    }

    @IsTest
    static void slidingInto60DaysRaisesATask() {
        Loan__c l = DayshiftTestData.loan('CU10000006', 'D30', 59, 500);
        insert l;
        l.Bucket__c = 'D60';
        l.Days_Past_Due__c = 60;
        update l;
        List<Task> t = [SELECT Subject, Priority FROM Task WHERE WhatId = :l.Id];
        Assert.areEqual(1, t.size());
        Assert.areEqual('Now 60 days late: CU10000006', t[0].Subject);
        // getting better raises nothing
        l.Bucket__c = 'D30';
        update l;
        Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhatId = :l.Id]);
    }

    @IsTest
    static void aPaymentThatCoversThePromiseKeepsIt() {
        Loan__c l = DayshiftTestData.loan('CU10000007', 'D30', 40, 500);
        insert l;
        Promise__c small = new Promise__c(Loan__c = l.Id, Amount__c = 300, Due_Date__c = Date.today().addDays(5), Status__c = 'Open');
        Promise__c large = new Promise__c(Loan__c = l.Id, Amount__c = 900, Due_Date__c = Date.today().addDays(5), Status__c = 'Open');
        insert new List<Promise__c>{ small, large };

        l.Last_Payment_Date__c = Date.today();
        l.Last_Payment_Amount__c = 350;
        update l;

        Assert.areEqual('Kept', [SELECT Status__c FROM Promise__c WHERE Id = :small.Id].Status__c);
        Assert.areEqual('Open', [SELECT Status__c FROM Promise__c WHERE Id = :large.Id].Status__c);
    }

    @IsTest
    static void bucketOrder() {
        Assert.isTrue(LoanTriggerHandler.worse('D01', 'D30'));
        Assert.isFalse(LoanTriggerHandler.worse('D90', 'D60'));
    }
}
