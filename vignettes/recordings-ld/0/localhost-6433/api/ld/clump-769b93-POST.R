structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 422L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:56 GMT", 
        server = "uvicorn", `content-length` = "598", `content-type` = "application/json", 
        `x-request-id` = "80e586c2-8e47-4a82-acfe-0e64a42d35bc"), class = "httr2_headers"), 
    body = charToRaw("{\"error\":\"ld_refusal\",\"reason\":\"window_over_far\",\"message\":\"a 10,000,000 bp window reaches past 8,032,456 bp, where pairs are Not Measured\",\"store\":\"panukb-EUR-X-k15-cpra\",\"ld_id\":\"OGL-00006\",\"kind\":\"ld_store\",\"ancestry\":\"EUR\",\"t_far\":0.001,\"t_partner\":0.001,\"near_bp\":3000000,\"far_bp\":8032456,\"detail\":{\"error\":\"ld_refusal\",\"reason\":\"window_over_far\",\"message\":\"a 10,000,000 bp window reaches past 8,032,456 bp, where pairs are Not Measured\",\"store\":\"panukb-EUR-X-k15-cpra\",\"ld_id\":\"OGL-00006\",\"kind\":\"ld_store\",\"ancestry\":\"EUR\",\"t_far\":0.001,\"t_partner\":0.001,\"near_bp\":3000000,\"far_bp\":8032456}}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000229, 
    starttransfer = 0.032203, total = 0.032318), cache = new.env(parent = emptyenv())), class = "httr2_response")
