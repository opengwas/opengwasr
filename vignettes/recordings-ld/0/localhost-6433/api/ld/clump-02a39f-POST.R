structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:44:58 GMT", 
        server = "uvicorn", location = "/api/jobs/e28b0d35", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "b3519eab-94b0-4639-a09e-651b4c986127"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"e28b0d35\",\"status_url\":\"/api/jobs/e28b0d35\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:e0c980f499820b2bfc827ec66871c78c20accf380155cd1fcf7cd9ef5e955b34\",\"query_hash\":\"sha256:e0c980f499820b2bfc827ec66871c78c20accf380155cd1fcf7cd9ef5e955b34\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.00025, 
    starttransfer = 0.067704, total = 0.067841), cache = new.env(parent = emptyenv())), class = "httr2_response")
