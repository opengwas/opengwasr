structure(list(method = "POST", url = "http://localhost:6433/api/associations", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:44:48 GMT", 
        server = "uvicorn", location = "/api/jobs/0f048149", 
        `retry-after` = "4", `x-ogdb-cost-estimate` = "3", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "d7a055a4-b635-474f-a9b5-1365dd1fd34b"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"0f048149\",\"status_url\":\"/api/jobs/0f048149\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:bdc637527736bc86ed8ac7f8bcdcd5fd204edcdbd6d38074fc6f384ce0de6b7d\",\"query_hash\":\"sha256:bdc637527736bc86ed8ac7f8bcdcd5fd204edcdbd6d38074fc6f384ce0de6b7d\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.00014, 
    starttransfer = 0.043722, total = 0.043829), cache = new.env(parent = emptyenv())), class = "httr2_response")
