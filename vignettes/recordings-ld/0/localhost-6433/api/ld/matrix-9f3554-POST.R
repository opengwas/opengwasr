structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:07 GMT", 
        server = "uvicorn", location = "/api/jobs/b85d0137", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "fe692ae8-4279-4232-a6d1-e5182419048e"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"b85d0137\",\"status_url\":\"/api/jobs/b85d0137\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:56f4de513ec54cef8bdf5021fd22d7bd96335b417a6913749abd2defc305e9da\",\"query_hash\":\"sha256:56f4de513ec54cef8bdf5021fd22d7bd96335b417a6913749abd2defc305e9da\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000162, 
    starttransfer = 0.031406, total = 0.031532), cache = new.env(parent = emptyenv())), class = "httr2_response")
