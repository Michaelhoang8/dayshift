@IsTest
private class CollectionsDeskControllerTest {

    @TestSetup
    static void setup() {
        // users and permission sets are setup objects: create them in their own context
        System.runAs(new User(Id = UserInfo.getUserId())) {
            DayshiftTestData.collector();
        }
        insert new List<Loan__c>{
            DayshiftTestData.loan('CU10000001', 'D01', 5, 40),
            DayshiftTestData.loan('CU10000002', 'D30', 40, 600),
            DayshiftTestData.loan('CU10000003', 'D90', 110, 4200)
        };
    }

    static User collector() {
        return [SELECT Id FROM User WHERE LastName = 'Collector' AND IsActive = true ORDER BY CreatedDate DESC LIMIT 1];
    }

    @IsTest
    static void queueIsWorstFirstAndFilters() {
        System.runAs(collector()) {
            List<Loan__c> all = CollectionsDeskController.getQueue(null, null, null);
            Assert.areEqual(3, all.size());
            Assert.areEqual('CU10000003', all[0].Name);
            Assert.areEqual(1, CollectionsDeskController.getQueue('D30', null, 10).size());
            Assert.areEqual(0, CollectionsDeskController.getQueue(null, 'MTG', 10).size());
        }
    }

    @IsTest
    static void summaryCountsBuckets() {
        System.runAs(collector()) {
            Loan__c l = [SELECT Id FROM Loan__c WHERE Name = 'CU10000002'];
            CollectionsDeskController.logPromise(l.Id, 250, Date.today().addDays(7), 'Paying Friday');
            CollectionsDeskController.Summary s = CollectionsDeskController.getSummary();
            Assert.areEqual(1, s.loansByBucket.get('D90'));
            Assert.areEqual(4200, s.pastDueByBucket.get('D90'));
            Assert.areEqual(0, s.loansByBucket.get('D60'));
            Assert.areEqual(1, s.openPromises);
            Assert.areEqual(250, s.promisedAmount);
        }
    }

    @IsTest
    static void promisesNeedAnAmountAndAFutureDate() {
        System.runAs(collector()) {
            Loan__c l = [SELECT Id FROM Loan__c WHERE Name = 'CU10000001'];
            for (List<Object> bad : new List<List<Object>>{
                new List<Object>{ null, Date.today() }, new List<Object>{ 50, Date.today().addDays(-2) }
            }) {
                try {
                    CollectionsDeskController.logPromise(l.Id, (Decimal) bad[0], (Date) bad[1], null);
                    Assert.fail('expected a validation message');
                } catch (AuraHandledException e) {
                    Assert.isNotNull(e.getMessage());
                }
            }
            Assert.areEqual(0, [SELECT COUNT() FROM Promise__c]);
        }
    }
}
