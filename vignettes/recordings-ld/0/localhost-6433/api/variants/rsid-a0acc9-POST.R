structure(list(method = "POST", url = "http://localhost:6433/api/variants/rsid", 
    status_code = 202L, headers = structure(list(date = "Mon, 21 Dec 2026 22:21:11 GMT", 
        server = "uvicorn", location = "/api/jobs/5a2b4720", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "3", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "df9a1cbf"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"5a2b4720\",\"status_url\":\"/api/jobs/5a2b4720\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:b92a7632bfdd08378e95b32b5c132e35233ab23f3b11bb94272f9cdb694a55e1\",\"query_hash\":\"sha256:b92a7632bfdd08378e95b32b5c132e35233ab23f3b11bb94272f9cdb694a55e1\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.6e-05, 
    starttransfer = 0.012487, total = 0.012703), cache = new.env(parent = emptyenv())), class = "httr2_response")
