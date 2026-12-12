# Generates the PLINK Reference that comes with opengwasr, `ref.{bed,bim,fam}` (synthetic: no real
# people). The tests and the Local Source vignette both read it, as `file.path(system.file("plink", package = "opengwasr"), "ref")`.
#
#   Rscript inst/plink/make-reference.R      # PLINK 1.9 from genetics.binaRies, else on the PATH
#
# 300 individuals (all female, so chromosome X is diploid), 46 variants. Genotypes come from
# haplotypes drawn with a shared latent factor per LD block, so each block's variants are in LD with
# each other and blocks are independent. The rsIDs of the fake Data API's coronary artery disease
# and BMI top hits (tests/testthat/fake-server.R) are among the variants, in two blocks on
# chromosomes 9 and 16; rs10738610 is deliberately left out, so a top hit the reference lacks
# exists. So are a few of the real CAD and BMI index variants the LD vignette clumps (each alone).
# Appended last (#55): the rsIDs of the top hits of the bundled 0.4.0 contract Store Releases
# (inst/stores/contract, Analyses a, b and c, at 5e-8 and b's at 5e-4), at their GRCh38 positions,
# with the CPRA's ALT as A1 and its REF as A2, so the sign of r is for ALT (ADR 0007). rs10020,
# rs5000 and rs10070 are one LD block, rs10213 and rs10214 another; the rest are alone. a's
# MT:5005:T:C (rs10254) and MT:6006:G:T (rs10255) are left out, so top hits the reference lacks
# exist, as is a's 1:621022:G:A, which has no rsID. rs5000 names two CPRAs (1:660561:T:A and
# 1:660561:T:C); the reference holds it as 1:660561:T:A. `a1_freq` is A1's frequency: rs10070's
# ALT is its major allele, so a PLINK 1.9 call without `--keep-allele-order`, which makes the minor
# allele A1, flips the sign of its r, and the ALT-sign test sees it. Tests never read this script's numbers:
# they decode the `.bed` themselves (helper-plink.R) and compute r and the clumps in plain R.
plink <- if (requireNamespace("genetics.binaRies", quietly = TRUE)) {
  genetics.binaRies::get_plink_binary()
} else {
  unname(Sys.which("plink"))
}
stopifnot(nzchar(plink))
set.seed(20261123)
n <- 300

variant <- function(rsid, chr, bp, a1, a2, block, rho, a1_freq) {
  data.frame(rsid = rsid, chr = chr, bp = bp, a1 = a1, a2 = a2, block = block, rho = rho, a1_freq = a1_freq,
             stringsAsFactors = FALSE)
}
v <- rbind(
  # chromosome 9, one tight block around the CAD hits, then a looser neighbour block
  variant("rs4977574",  9, 22098575, "G", "A", "A", 0.90, 0.45),
  variant("rs2891168",  9, 22098620, "G", "A", "A", 0.90, 0.48),
  variant("rs9001",     9, 22101000, "T", "C", "A", 0.80, 0.40),
  variant("rs10757275", 9, 22106226, "G", "A", "A", 0.70, 0.42),
  variant("rs9002",     9, 22110000, "A", "G", "A", 0.55, 0.30),
  variant("rs1333049",  9, 22115503, "C", "G", "B", 0.80, 0.47),
  variant("rs9003",     9, 22116000, "T", "A", "B", 0.80, 0.35),
  variant("rs9004",     9, 22300000, "A", "C", "C", 0.00, 0.30),
  # chromosome 9, far away: independent
  variant(sprintf("rs91%02d", 1:10), 9, 30000000 + (1:10) * 500000, "A", "G", paste0("far", 1:10), 0, 0.3),
  # chromosome 16
  variant("rs1421085",  16, 53767042, "C", "T", "D", 0.85, 0.40),
  variant("rs1558902",  16, 53767100, "T", "A", "D", 0.85, 0.40),
  variant("rs9939609",  16, 53800000, "A", "T", "D", 0.60, 0.35),
  variant(sprintf("rs16%02d", 1:10), 16, 60000000 + (1:10) * 200000, "G", "C", paste0("far16", 1:10), 0, 0.3),
  # real CAD index variants (vignette("ld")), each alone
  variant("rs55730499", 6, 160584578, "C", "T", "L", 0, 0.30),
  variant("rs7528419", 1, 109274570, "A", "G", "M", 0, 0.30),
  variant("rs4711863", 6, 12915185, "C", "G", "N", 0, 0.30),
  # real BMI index variants (vignette("ld")), each alone
  variant("rs56094641", 16, 53772541, "A", "G", "O", 0, 0.40),
  variant("rs6567160", 18, 60161902, "C", "T", "P", 0, 0.30),
  variant("rs539515", 1, 177919890, "A", "C", "Q", 0, 0.30),
  # the contract Store Releases' top hits: A1 is the CPRA's ALT, A2 its REF
  variant("rs10020", 1, 619020, "G", "A", "R", 0.90, 0.34),   # 1:619020:A:G, a and b
  variant("rs10042", 1, 640041, "C", "T", "S", 0.00, 0.47),   # 1:640041:T:C, c
  variant("rs5000", 1, 660561, "A", "T", "R", 0.85, 0.40),    # 1:660561:T:A, a
  variant("rs10070", 1, 664065, "C", "T", "R", 0.80, 0.86),   # 1:664065:T:C, a; ALT the major allele
  variant("rs10110", 1, 701102, "T", "G", "T", 0.00, 0.29),   # 1:701102:G:T, b
  variant("rs10205", 2, 44035, "G", "C", "U", 0.00, 0.25),    # 2:44035:C:G, b at 5e-4
  variant("rs10213", 23, 96827, "T", "C", "V", 0.85, 0.45),   # X:96827:C:T, a
  variant("rs10214", 23, 97828, "C", "A", "V", 0.85, 0.07),   # X:97828:A:C, a
  variant("rs10230", 23, 113844, "G", "A", "W", 0.00, 0.39)   # X:113844:A:G, b at 5e-4
)
stopifnot(nrow(v) == 46, !anyDuplicated(v$rsid))

latent <- list()
haplotype <- function(v) {
  if (is.null(latent[[v$block]])) latent[[v$block]] <<- matrix(rnorm(2 * n), ncol = 2)
  f <- latent[[v$block]]
  z <- sqrt(v$rho) * f + sqrt(1 - v$rho) * matrix(rnorm(2 * n), ncol = 2)
  (z < qnorm(v$a1_freq)) * 1L  # 1 = the A1 allele
}
dosage <- sapply(seq_len(nrow(v)), function(i) { h <- haplotype(v[i, ]); h[, 1] + h[, 2] })

dir <- tempfile("ref"); dir.create(dir)
ped <- data.frame(fid = sprintf("F%03d", 1:n), iid = sprintf("I%03d", 1:n), pat = 0, mat = 0, sex = 2, pheno = -9)
alleles <- function(i, d) {
  a1 <- v$a1[[i]]; a2 <- v$a2[[i]]
  c(paste(a2, a2), paste(a1, a2), paste(a1, a1))[d + 1]
}
g <- sapply(seq_len(nrow(v)), function(i) alleles(i, dosage[, i]))
write.table(cbind(ped, g), file.path(dir, "ref.ped"), quote = FALSE, row.names = FALSE, col.names = FALSE)
write.table(data.frame(v$chr, v$rsid, 0, as.integer(v$bp)), file.path(dir, "ref.map"), quote = FALSE, row.names = FALSE, col.names = FALSE)
out <- normalizePath(file.path(dirname(sub("--file=", "", grep("--file=", commandArgs(), value = TRUE))), "ref"), mustWork = FALSE)
# A1 is set by `--a1-allele`: from a `.ped`, PLINK 1.9 otherwise makes the minor allele A1.
write.table(v[c("rsid", "a1")], file.path(dir, "a1.txt"), quote = FALSE, row.names = FALSE, col.names = FALSE)
status <- system2(plink, c("--file", shQuote(file.path(dir, "ref")), "--a1-allele", shQuote(file.path(dir, "a1.txt")),
                           "2", "1", "--make-bed", "--keep-allele-order", "--out", shQuote(out)), stdout = FALSE)
stopifnot(status == 0)
unlink(paste0(out, c(".log", ".nosex")))
bim <- utils::read.table(paste0(out, ".bim"), colClasses = "character")
stopifnot(identical(bim$V2, v$rsid[match(bim$V2, v$rsid)]), identical(bim$V5, v$a1[match(bim$V2, v$rsid)]))
