@IsTest
private class ExtractResourceTest {

    static RestResponse post(String body) {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/nightshift/extract';
        req.httpMethod = 'POST';
        req.requestBody = Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();
        ExtractResource.receive();
        return RestContext.response;
    }

    @IsTest
    static void acceptsAnExtract() {
        RestResponse res = post(DayshiftTestData.csv(new List<String>{
            DayshiftTestData.row('CU10000001', 'M1000001', 'AUT', 'A', 312.40, 34, 'D30', '20261130')
        }));
        Assert.areEqual(200, res.statusCode);
        Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.responseBody.toString());
        Assert.areEqual(1, body.get('loansCreated'));
    }

    @IsTest
    static void refusesAFileItCannotRead() {
        RestResponse res = post('not,a,real,extract\n');
        Assert.areEqual(400, res.statusCode);
        Assert.isTrue(res.responseBody.toString().contains('Unexpected header'));
    }
}
