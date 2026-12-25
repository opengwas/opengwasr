structure(list(method = "POST", url = "http://localhost:6433/api/variants/chrpos", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:47 GMT", 
        server = "uvicorn", location = "/api/jobs/9b54463a", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "998898a9-821d-41ac-b53b-f4fd708ce062"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"9b54463a\",\"status_url\":\"/api/jobs/9b54463a\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:0a30ac5a4e6d55784050e0604f78fff358b8772289455e93c7a4c559eea660d2\",\"query_hash\":\"sha256:0a30ac5a4e6d55784050e0604f78fff358b8772289455e93c7a4c559eea660d2\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000107, 
    starttransfer = 0.013275, total = 0.013483), cache = new.env(parent = emptyenv())), class = "httr2_response")
