structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:17 GMT", 
        server = "uvicorn", location = "/api/jobs/b877ab45", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "cb32e219-b400-4e95-aa8f-542c01275dfa"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"b877ab45\",\"status_url\":\"/api/jobs/b877ab45\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:59c17fe015decfc2a629f5c11d4204e9ff9b1ff49203c0c860c34f2e9adf62cc\",\"query_hash\":\"sha256:59c17fe015decfc2a629f5c11d4204e9ff9b1ff49203c0c860c34f2e9adf62cc\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.6e-05, 
    starttransfer = 0.014629, total = 0.014715), cache = new.env(parent = emptyenv())), class = "httr2_response")
