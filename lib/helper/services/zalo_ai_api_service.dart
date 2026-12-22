import 'dart:async';

/// Service gọi API xử lý AI cho luồng Zalo OA ↔ Chat nội bộ.
///
/// Hiện tại toàn bộ các hàm đang trả về dữ liệu giả lập (mock).
/// Khi tích hợp backend AI riêng, chỉ cần thay thế phần thân mỗi hàm
/// bằng lời gọi HTTP tới endpoint tương ứng mà không cần sửa UI.
class ZaloAiApiService {
  ZaloAiApiService._();

  static final ZaloAiApiService instance = ZaloAiApiService._();

  /// Base URL của backend AI riêng (sẽ cấu hình khi nối API thật).
  String baseUrl = const String.fromEnvironment(
    'AI_API_BASE_URL',
    defaultValue: 'https://api.example.com/v1',
  );

  /// Gửi tin nhắn của khách hàng từ Zalo lên AI để sinh câu trả lời tư vấn / deal giá.
  /// Endpoint dự kiến: POST /ai/zalo/reply
  Future<AiReplyResult> processCustomerMessage({
    required String customerName,
    required String message,
  }) async {
    await Future.delayed(const Duration(milliseconds: 550));
    final lower = message.toLowerCase();

    // Khách xác nhận gửi Giám đốc duyệt -> chuyển sang luồng trình duyệt ở /chat
    if (lower.contains('duyệt') || lower.contains('ok em')) {
      return const AiReplyResult(
        replyText:
            'Dạ em đã tạo phiếu đề xuất mã SO0128 và chuyển Giám đốc xem duyệt rồi ạ. Ngay khi sếp duyệt xong em sẽ gửi Báo giá chính thức & mã QR đặt cọc cho anh Tư liền ạ!',
        shouldPresentApproval: true,
        orderCode: 'SO0128',
      );
    }

    // Khách trả giá (chứa số giá hoặc từ khóa deal)
    if (lower.contains('28') ||
        lower.contains('chốt') ||
        lower.contains('giảm') ||
        lower.contains('bớt')) {
      return const AiReplyResult(
        replyText:
            'Dạ cá Ao 07 đợt này thịt trắng, đồng size 0.8–1 kg rất đẹp anh Tư ạ. Mức 28.300 đ/kg (tổng 84.900.000 đ cho 3.000 kg, cân tại ao lúc 15:00 ngày mai) hơi vượt mức tự chủ của em một chút, anh xác nhận giúp em để em trình Giám đốc duyệt ngoại lệ ngay nhé!',
      );
    }

    // Khách hỏi giá lần đầu
    return const AiReplyResult(
      replyText:
          'Dạ em chào anh Tư ạ! Trại cá Cửu Long hiện có Cá tra thương phẩm size 0.8–1.0 kg/con tại Ao 07 (tồn 18.500 kg), đủ 3 tấn cân chiều mai ạ.\n'
          '• Giá niêm yết hôm nay: 29.500 đ/kg (cân tại ao).\n'
          '• Dự kiến 3.000 kg: 88.500.000 đ.\n'
          'Anh lấy 3 tấn muốn chốt ở mức giá và khung giờ qua ao mấy giờ để em kiểm tra ưu đãi hỗ trợ anh ạ?',
    );
  }

  /// Gửi yêu cầu để AI trích xuất dữ liệu tạo Form Trình Duyệt Giá từ tin nhắn Zalo.
  /// Endpoint dự kiến: POST /ai/zalo/quote-proposal
  Future<AiQuoteProposal> extractQuoteForApproval({
    required String customerName,
    required String message,
  }) async {
    await Future.delayed(const Duration(milliseconds: 250));
    final qtyMatch = RegExp(r'(\d[\d.,]*)').firstMatch(message);
    final rawQty = qtyMatch?.group(1)?.replaceAll(RegExp(r'[.,]'), '');
    final parsed = int.tryParse(rawQty ?? '');
    final qty = (parsed != null && parsed >= 100) ? parsed : 3000;

    return AiQuoteProposal(
      orderCode: 'SO0128',
      product: 'Cá tra thương phẩm size 0.8–1.0 kg/con (Ao 07)',
      pondNote: 'Ao 07 · Tồn 18,500 kg',
      quantity: qty,
      listedPrice: 29500,
      floorPrice: 27800,
      dealPrice: 28300,
      leadTime: '15:00 ngày mai',
    );
  }

  /// Gửi ảnh / metadata biên lai chuyển khoản cho AI Vision đọc & đối soát 5 tiêu chí.
  /// Endpoint dự kiến: POST /ai/vision/verify-receipt
  Future<AiReceiptVerificationResult> verifyDepositReceipt({
    required String orderCode,
    required Map<String, dynamic> receiptMeta,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final txCode = receiptMeta['txCode']?.toString() ?? 'FT263529918472';
    final receiverAccount =
        receiptMeta['receiverAccount']?.toString() ?? '123456789';
    final amount = receiptMeta['amount']?.toString() ?? '25,470,000 đ';
    final content = receiptMeta['content']?.toString() ?? 'COC $orderCode';

    return AiReceiptVerificationResult(
      status: 'auto_verified',
      confidencePercent: 98,
      txCode: txCode,
      receiverAccount: receiverAccount,
      amountText: amount,
      transferContent: content,
      checks: [
        AiReceiptCheckItem(
          label: '1. Biên lai hợp lệ',
          detail: 'Thành công (98%)',
          passed: true,
        ),
        AiReceiptCheckItem(
          label: '2. Tài khoản nhận',
          detail: 'ACB · $receiverAccount (Khớp)',
          passed: true,
        ),
        AiReceiptCheckItem(
          label: '3. Số tiền cọc',
          detail: '$amount (Đủ 30%)',
          passed: true,
        ),
        AiReceiptCheckItem(
          label: '4. Nội dung CK',
          detail: '$content (Khớp mã đơn)',
          passed: true,
        ),
        AiReceiptCheckItem(
          label: '5. Chống trùng mã GD',
          detail: '$txCode (Chưa từng sử dụng)',
          passed: true,
        ),
      ],
    );
  }

  /// Gọi API duyệt báo giá & sinh nội dung tin nhắn kèm thông tin VietQR gửi khách.
  /// Endpoint dự kiến: POST /ai/zalo/approve-quote
  Future<String> buildApprovedQuoteMessage({
    required String customerName,
    required String orderCode,
    required String product,
    required int quantity,
    required int unitPrice,
    required int total,
    required int deposit,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return 'Dạ tin vui ạ! Giám đốc đã duyệt giá ưu đãi cho đơn hàng $orderCode của $customerName:\n'
        '• Mặt hàng: $product\n'
        '• Số lượng dự kiến: ${_formatVnd(quantity)} kg (cân tại Ao 07)\n'
        '• Đơn giá chính thức: ${_formatVnd(unitPrice)} đ/kg\n'
        '• Tổng dự kiến: ${_formatVnd(total)} đ\n'
        '• Đặt cọc giữ ao 30%: ${_formatVnd(deposit)} đ\n'
        '• Cú pháp CK: COC $orderCode\n'
        'Anh quét mã VietQR dưới đây và gửi ảnh biên lai vào đây giúp em nhé!';
  }

  /// Gọi API từ chối báo giá & sinh câu đề xuất mức giá mới gửi khách.
  /// Endpoint dự kiến: POST /ai/zalo/reject-quote
  Future<String> buildRejectedQuoteMessage({
    required String customerName,
    required String orderCode,
    required int suggestedPrice,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return 'Dạ anh Tư ơi, Giám đốc vừa xem đơn $orderCode và báo Ao 07 cá rất đẹp nên giá tốt nhất có thể xuất là ${_formatVnd(suggestedPrice)} đ/kg ạ. Anh cân nhắc chốt giúp em mức ${_formatVnd(suggestedPrice)} đ/kg nhé!';
  }

  /// Gọi API xác nhận cọc & chốt đơn sang `sale`, sinh tin nhắn hoàn tất gửi khách.
  /// Endpoint dự kiến: POST /ai/zalo/confirm-deposit
  Future<String> buildConfirmedOrderMessage({
    required String orderCode,
    required String amount,
    required String txCode,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return 'Dạ em đã xác nhận đặt cọc thành công cho đơn $orderCode rồi ạ!\n'
        '• Số tiền đã nhận: $amount (Mã GD: $txCode)\n'
        '• Trạng thái đơn hàng: ĐÃ CHỐT ĐƠN (sale)\n'
        '• Lịch kéo cá: 15:00 ngày mai tại Ao 07 (3.000 kg Cá tra thương phẩm).\n'
        'Bên em đã giữ Ao 07 và báo tổ kéo cá chuẩn bị sẵn sàng. Cảm ơn anh Tư ạ!';
  }

  String _formatVnd(int value) {
    final str = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      final revIndex = str.length - i;
      buffer.write(str[i]);
      if (revIndex > 1 && revIndex % 3 == 1) {
        buffer.write(',');
      }
    }
    return buffer.toString();
  }
}

class AiReplyResult {
  final String replyText;
  final bool shouldPresentApproval;
  final String? orderCode;

  const AiReplyResult({
    required this.replyText,
    this.shouldPresentApproval = false,
    this.orderCode,
  });
}

class AiQuoteProposal {
  final String orderCode;
  final String product;
  final String pondNote;
  final int quantity;
  final int listedPrice;
  final int floorPrice;
  final int dealPrice;
  final String leadTime;

  const AiQuoteProposal({
    required this.orderCode,
    required this.product,
    required this.pondNote,
    required this.quantity,
    required this.listedPrice,
    required this.floorPrice,
    required this.dealPrice,
    required this.leadTime,
  });
}

class AiReceiptVerificationResult {
  final String status;
  final int confidencePercent;
  final String txCode;
  final String receiverAccount;
  final String amountText;
  final String transferContent;
  final List<AiReceiptCheckItem> checks;

  const AiReceiptVerificationResult({
    required this.status,
    required this.confidencePercent,
    required this.txCode,
    required this.receiverAccount,
    required this.amountText,
    required this.transferContent,
    required this.checks,
  });
}

class AiReceiptCheckItem {
  final String label;
  final String detail;
  final bool passed;

  const AiReceiptCheckItem({
    required this.label,
    required this.detail,
    required this.passed,
  });
}
