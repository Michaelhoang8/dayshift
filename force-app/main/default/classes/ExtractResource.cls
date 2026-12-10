/**
 * POST /services/apexrest/nightshift/extract
 * Body: the CSV written by nightshift's collections extract (text/csv).
 * Returns the import counts as JSON. A file that can't be read is refused
 * whole with 400, the way the batch refuses a bad file.
 */
@RestResource(urlMapping='/nightshift/extract')
global with sharing class ExtractResource {

    @HttpPost
    global static void receive() {
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');
        try {
            ExtractImportService.ImportResult result =
                ExtractImportService.importCsv(RestContext.request.requestBody.toString());
            res.statusCode = 200;
            res.responseBody = Blob.valueOf(JSON.serialize(result));
        } catch (ExtractImportService.ExtractException e) {
            res.statusCode = 400;
            res.responseBody = Blob.valueOf(JSON.serialize(new Map<String, String>{ 'error' => e.getMessage() }));
        }
    }
}
