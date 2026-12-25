structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:02 GMT", 
        server = "uvicorn", location = "/api/jobs/0ec450e5", 
        `retry-after` = "5", `x-ogdb-cost-estimate` = "4", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "db8ee530-a913-49cd-9f66-e6813beaddfc"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"0ec450e5\",\"status_url\":\"/api/jobs/0ec450e5\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:c2f591df897d93c06d1616b9d3ecc525f0b066fb35d627c2390ae06d6a23e356\",\"query_hash\":\"sha256:c2f591df897d93c06d1616b9d3ecc525f0b066fb35d627c2390ae06d6a23e356\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000129, 
    starttransfer = 0.022923, total = 0.023212), cache = new.env(parent = emptyenv())), class = "httr2_response")
