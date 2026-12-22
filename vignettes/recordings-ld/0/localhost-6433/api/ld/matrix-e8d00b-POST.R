structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Mon, 21 Dec 2026 22:21:07 GMT", 
        server = "uvicorn", location = "/api/jobs/236ff3cc", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "9c44a32a"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"236ff3cc\",\"status_url\":\"/api/jobs/236ff3cc\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:2e5ee5d1af50164e535ab7bd50430a4da2cfd5101bfcbe2c839e2bc20423cf41\",\"query_hash\":\"sha256:2e5ee5d1af50164e535ab7bd50430a4da2cfd5101bfcbe2c839e2bc20423cf41\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.1e-05, 
    starttransfer = 0.008903, total = 0.009152), cache = new.env(parent = emptyenv())), class = "httr2_response")
