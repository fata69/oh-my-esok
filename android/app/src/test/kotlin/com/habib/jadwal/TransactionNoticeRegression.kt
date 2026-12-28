package com.habib.jadwal

fun main() {
    fun read(text: String) = TransactionNotices.parse("DANA", "DANA", text)
    check(TransactionNotices.parse("BCA mobile", "BCA mobile", "Dana Masuk Rp 10.000,00") ==
        TransactionNotice(10000, "income", false))
    check(read("Kamu berhasil menerima Rp25.042 dari teman") == TransactionNotice(25042, "income", false))
    check(read("Pembayaran QRIS berhasil Rp 125.000,00") == TransactionNotice(125000, "expense", false))
    val merchant = read("Pembayaran QRIS di McDonald's sebesar Rp25.000 berhasil")?.merchantKey
    check(merchant == "7411dae0d6496adbdd83ccf6ff9278e1e1c1f159ed9c359f2f8447c39771dae9")
    check(read("Pembayaran Rp20.000 di MCDONALDS berhasil")?.merchantKey == merchant)
    check(read("Pembayaran Rp20.000 di rekening 12345678 berhasil")?.merchantKey == null)
    check(read("Transfer keluar ke teman di McDonalds Rp20.000 berhasil")?.merchantKey == null)
    check(TransactionNotices.parse("Gmail", "DANA", "Pembayaran Rp10.000 di McDonalds berhasil")?.merchantKey == null)
    check(read("Transfer keluar IDR 150000 berhasil") == TransactionNotice(150000, "expense", true))
    check(read("Top up berhasil Rp50.000")?.review == true)
    check(TransactionNotices.parse("Gmail", "Bank Jago", "Pembayaran berhasil Rp 1.000.000") ==
        TransactionNotice(1000000, "expense", true))
    check(TransactionNotices.parse("Gmail", "Toko", "Pembayaran berhasil Rp 1.000.000") == null)
    check(TransactionNotices.parse("Other", "DANA", "Dana Masuk Rp10.000") == null)
    for (text in listOf(
        "Pembayaran berhasil. Saldo tersedia Rp123.000", "Pembayaran berhasil, saldo Anda: Rp50.000",
        "Pembayaran gagal Rp1000", "Promo pembayaran berhasil Rp50.000",
        "Dana masuk Rp100.000. Saldo Rp200.000", "Dana masuk Rp100.000,50",
        "Pembayaran berhasil Rp10,000.00","Pembayaran berhasil Rp10.00",
        "Kode OTP pembayaran berhasil Rp10.000", "Pembayaran berhasil Rp1,5 juta",
        "Kamu menerima voucher Rp25.000", "Pembayaran belum berhasil Rp10.000",
        "Pembayaran berhasil Rp1.000,00 OTP 123456", "Saldo Rp10.000",
        "Kamu menerima Rp20000 dan pembayaran berhasil", "Rp25.000 diterima dari promo",
        "Pembayaran berhasil Rp0", "Dana masuk Rp1.000.000.000.000", "Dana masuk Rp1.200.34",
        "Dana masuk Rp10 rb", "Dana masuk Rp. 1000,01", "Dana masuk Rp10 000",
        "Pembayaran berhasil Rp30.000 refund", "Dana masuk Rp1000 menunggu konfirmasi",
    )) check(read(text) == null) { text }
    println("Transaction notice checks passed")
}
