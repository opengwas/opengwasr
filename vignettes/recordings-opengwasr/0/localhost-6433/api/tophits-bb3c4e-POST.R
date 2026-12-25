structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:55 GMT", 
        server = "uvicorn", location = "/api/jobs/bda3faea", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "3", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "ae41e7a7-3e72-4f12-b8d4-0cfa1598d576"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"bda3faea\",\"status_url\":\"/api/jobs/bda3faea\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:1559cd620d82d70c5b6b5af9e9e6aac6fa6d67853196f2c6a501cfc25391ad56\",\"query_hash\":\"sha256:1559cd620d82d70c5b6b5af9e9e6aac6fa6d67853196f2c6a501cfc25391ad56\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.4e-05, 
    starttransfer = 0.012231, total = 0.012299), cache = new.env(parent = emptyenv())), class = "httr2_response")
