structure(list(method = "POST", url = "http://localhost:6433/api/associations", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:16 GMT", 
        server = "uvicorn", location = "/api/jobs/833d73c4", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "f88a5818-db0c-4171-a830-682e42829062"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"833d73c4\",\"status_url\":\"/api/jobs/833d73c4\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:5fdc4646ceb6f33a16dac9c2f1afcb1ecff3e613e7b7456581c9a6d789a795d2\",\"query_hash\":\"sha256:5fdc4646ceb6f33a16dac9c2f1afcb1ecff3e613e7b7456581c9a6d789a795d2\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.4e-05, 
    starttransfer = 0.01023, total = 0.010484), cache = new.env(parent = emptyenv())), class = "httr2_response")
