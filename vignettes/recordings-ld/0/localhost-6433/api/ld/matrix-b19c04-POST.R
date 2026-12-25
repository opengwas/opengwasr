structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:58:05 GMT", 
        server = "uvicorn", location = "/api/jobs/426608e3", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "d7acdb27-1faa-4565-80e9-2417e93629b6"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"426608e3\",\"status_url\":\"/api/jobs/426608e3\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:dc071901733e5343ae40429c2e8ba5639baececca90ac48b60421c23daadbf52\",\"query_hash\":\"sha256:dc071901733e5343ae40429c2e8ba5639baececca90ac48b60421c23daadbf52\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.6e-05, 
    starttransfer = 0.011224, total = 0.011468), cache = new.env(parent = emptyenv())), class = "httr2_response")
