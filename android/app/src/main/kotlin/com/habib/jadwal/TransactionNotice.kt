package com.habib.jadwal

/** Only these fields may leave the parser. Never forward notification text. */
internal data class TransactionNotice(
    val amount: Long, val kind: String, val review: Boolean, val merchantKey: String? = null,
)

internal object TransactionNotices {
    val sources = mapOf(
        "id.dana" to "DANA",
        "com.gojek.gopay" to "GoPay",
        "ovo.id" to "OVO",
        "com.shopeepay.id" to "ShopeePay",
        "com.telkom.mwallet" to "LinkAja",
        "com.isaku.app" to "i.saku",
        "com.bca" to "BCA mobile",
        "com.bca.mybca.omni.android" to "myBCA",
        "com.jago.digitalBanking" to "Jago",
        "id.bmri.livin" to "Livin’ by Mandiri",
        "id.co.bri.brimo" to "BRImo",
        "id.bni.wondr" to "wondr by BNI",
        "co.id.bankbsi.superapp" to "BYOND by BSI",
        "com.bsm.activity2" to "BSI Mobile",
        "com.bcadigital.blu" to "blu by BCA Digital",
        "com.btpn.dc" to "Jenius",
        "id.co.bankbkemobile.digitalbank" to "SeaBank",
        "com.bnc.finance" to "neobank",
        "id.co.bankfama.android" to "Superbank",
        "bjj.bank.digital.indo.prod" to "Bank Saqu",
        "com.alloapp.yump" to "Allo Bank",
        "id.co.bankraya.apps" to "Raya",
        "net.myinfosys.PermataMobileX" to "Permata ME",
        "com.ocbcnisp.onemobileapp" to "OCBC mobile",
        "id.co.cimbniaga.mobile.android" to "OCTO by CIMB Niaga",
        "id.co.btn.mobilebanking.android" to "bale by BTN",
        "com.google.android.gm" to "Gmail",
    )
    private val exclude = Regex(
        """\b(otp|pin|password|kode|verifikasi|verification|rahasia|login|aktivasi|promo\w*|bonus|minimal|kesempatan|hadiah|bisa|klaim|potongan|reward|belanja minimal|transaksi mencurigakan|ingin|not|cancelled|canceled|please|cash back|win|otentikasi|passcode|sandi|token|diskon|voucher|cashback|dapatkan|menangkan|hingga|hemat|gagal|failed|belum|tidak|unsuccessful|pending|diproses|proses|menunggu|dibatalkan|batal|ditolak|tolak|declined|refund|pengembalian|dikembalikan|reversal|permintaan|request|tagihan|jatuh tempo|segera|silakan|yuk|akan|limit|saldo akhir|sisa saldo|minimum|maksimal|biaya admin|contoh)\b|https?://"""
    )
    private val currency = Regex("""\b(?:rp|idr)(?=[.\s\d])""")
    private val amount = Regex("""\b(?:rp|idr)\.?\s*([1-9]\d{0,2}(?:\.\d{3})+|[1-9]\d{0,11})(?:,00)?(?![\w]|[.,]\d|\s+\d|\s*(?:ribu|rb|jt|juta|k|miliar|milyar)\b)""")
    private val balanceOnly = Regex("""\b(?:saldo|balance|limit|biaya|fee|diskon|cashback)(?:\s+(?:anda|kamu|tersedia|saat ini|sekarang|rekening|adalah|sebesar|remaining|available)){0,4}\s*[:=-]?\s*$""")
    private val incoming = Regex("""\b(?:uang masuk|dana masuk|uang diterima|menerima|diterima dari|transfer masuk|transfer diterima|pemasukan|masuk ke kantong|dikreditkan|bertambah|received|credited|top[ -]?up berhasil)\b""")
    private val outgoing = Regex("""\b(?:pembayaran|pembelian|membayar|bayar|didebit|terdebit|berkurang|mengirim|transfer keluar|pengeluaran|penarikan|tarik tunai|payment|paid|debited)\b""")
    private val completed = Regex("""\b(?:berhasil|sukses|successful|success|completed|terdebit|didebit|debited|paid)\b""")
    private val uncertain = Regex("""\b(?:transfer|top[ -]?up|isi saldo|kirim|mengirim|antar kantong|pindah|tarik tunai|penarikan|kantong|pocket)\b""")
    private val mailIssuer = Regex("""^(?:dana(?: indonesia)?|bank jago|jago|mybca|bca(?: mobile)?|bank central asia|klikbca|gopay|gojek|ovo|shopeepay|linkaja|i[.]saku|bank mandiri|livin|brimo|bank bri|bri|bni|wondr|bsi|byond|blu|jenius|seabank|neobank|superbank|bank saqu|allo bank|bank raya|permata|ocbc|octo|cimb niaga|btn)(?:\b|$)""")
    private val strongIncome = Regex("""\b(?:uang masuk|dana masuk|menerima|dikreditkan|credited|received)\b""")
    private val strongExpense = Regex("""\b(?:pembayaran|pembelian|membayar|terdebit|didebit|debited|payment|paid)\b""")

    // Only explicit card/QR payment destinations. Never retain a raw message,
    // recipient, reference number, email or account as the matching key.
    private val destination = Regex(
        """\b(?:di|merchant\s*:|at)\s+([a-z][a-z0-9 &'’.-]{1,46}?)(?=\s+(?:sebesar|senilai|sejumlah|berhasil|sukses|rp\.?\s*\d|idr\s*\d|pada|tanggal|dengan|menggunakan)|\s*[,!]|[.]?\s*$)"""
    )
    private val unsupported = Regex("""\b(?:anda|kamu|dompet|aplikasi|rekening|nomor|no|akun|bank|qris|merchant|toko|sini|atas nama|a[.]n|ref|transaksi|saldo)\b|\d{4}""")
    private fun merchant(text: String): String? {
        val label = destination.findAll(text).singleOrNull()?.groupValues?.get(1) ?: return null
        if (unsupported.containsMatchIn(label)) return null
        val normalized = label.replace(Regex("[^a-z0-9]"), "")
        if (normalized.length !in 3..42 || normalized.count { it in 'a'..'z' } < 3) return null
        return java.security.MessageDigest.getInstance("SHA-256")
            .digest(("esok:merchant:v1:" + normalized).toByteArray(Charsets.UTF_8))
            .joinToString("") { (it.toInt() and 255).toString(16).padStart(2, '0') }
    }

    fun parse(source: String, title: String, body: String): TransactionNotice? {
        if (source !in sources.values || title.length + body.length > 2048) return null
        val mail = source == "Gmail"
        if (mail && !mailIssuer.containsMatchIn(title.trim().lowercase())) return null
        val text = "$title $body".lowercase().replace(Regex("""[\s\u00a0]+"""), " ")
        if (exclude.containsMatchIn(text) || currency.findAll(text).count() != 1) return null
        val match = amount.find(text) ?: return null
        if (balanceOnly.containsMatchIn(text.substring(0, match.range.first))) return null
        val value = match.groupValues[1].replace(".", "").toLongOrNull() ?: return null
        if (value !in 1L..999999999999L) return null
        val credit = incoming.containsMatchIn(text)
        val debit = outgoing.containsMatchIn(text)
        val transfer = uncertain.containsMatchIn(text)
        if (credit && debit || (!credit && !debit && !transfer)) return null
        if (!credit && !completed.containsMatchIn(text)) return null
        val strong: Regex = if (credit) strongIncome else strongExpense
        val review = mail || transfer || !strong.containsMatchIn(text)
        val key = if (!credit && !review) merchant(text) else null
        return TransactionNotice(value, if (credit) "income" else "expense", review, key)
    }
}
