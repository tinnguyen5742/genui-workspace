import 'dart:async';

import 'package:flutter_core/helper/services/gemini_api_service.dart';
import 'package:flutter_core/helper/services/zalo_bridge.dart';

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

  /// Gửi tin nhắn + lịch sử chat từ Zalo lên Gemini API (đọc Key, Context, Model từ /settings).
  Future<AiReplyResult> processCustomerMessage({
    required String customerName,
    required String message,
    required List<ZaloBridgeMessage> history,
  }) async {
    final replyText = await GeminiApiService.instance.generateZaloReply(
      customerName: customerName,
      history: history,
    );
    return AiReplyResult(replyText: replyText);
  }

  /// Nhờ Gemini trích xuất dữ liệu tạo Form Báo Giá từ đoạn hội thoại Zalo thực tế.
  Future<AiQuoteProposal?> extractQuoteForApproval({
    required String customerName,
    required String message,
    required List<ZaloBridgeMessage> history,
  }) async {
    try {
      final extracted = await GeminiApiService.instance.extractQuoteJson(
        history: history,
      );
      if (extracted != null) {
        final hasQuantity = extracted['hasQuantity'] == true;
        final shouldCreate = extracted['shouldCreateQuote'] == true;
        if (!hasQuantity || !shouldCreate) return null;

        final product = (extracted['product'] as String?)?.trim();
        final qty = (extracted['quantity'] as num?)?.toInt() ?? 0;
        if (qty <= 0) return null;

        final unitPrice = (extracted['unitPrice'] as num?)?.toInt() ?? 0;
        final listedPrice =
            (extracted['listedPrice'] as num?)?.toInt() ?? unitPrice;
        final effectiveUnitPrice = unitPrice > 0 ? unitPrice : listedPrice;
        final effectiveListed = listedPrice > 0
            ? listedPrice
            : effectiveUnitPrice;

        return AiQuoteProposal(
          orderCode: 'SO0128',
          product: (product != null && product.isNotEmpty)
              ? product
              : 'Sản phẩm theo yêu cầu khách hàng',
          pondNote: 'Trích xuất tự động từ Gemini AI',
          quantity: qty,
          listedPrice: effectiveListed,
          floorPrice: (effectiveListed * 0.92).round(),
          dealPrice: effectiveUnitPrice,
          leadTime: '3 - 5 ngày làm việc',
        );
      }
    } catch (_) {
      // Fallback sang phân tích từ khóa nếu chưa cấu hình API key hoặc lỗi JSON.
    }

    // Fallback an toàn: không bao giờ lấy số tiền (có đ / vnd) làm số lượng.
    final fullText = history
        .where((m) => m.fromZalo)
        .map((m) => m.text)
        .join(' ');
    final cleanedForQty = fullText.replaceAll(
      RegExp(r'\d[\d.,]*\s*(?:đ|vnđ|vnd|k)\b', caseSensitive: false),
      '',
    );
    final qtyMatch = RegExp(r'\b(\d[\d.,]*)\b').firstMatch(cleanedForQty);
    final rawQty = qtyMatch?.group(1)?.replaceAll(RegExp(r'[.,]'), '');
    final qty = int.tryParse(rawQty ?? '');
    if (qty == null || qty <= 0) return null;

    final priceMatch = RegExp(
      r'(\d[\d.,]*)\s*(?:đ|vnđ|vnd)\b',
      caseSensitive: false,
    ).firstMatch(message);
    final rawPrice = priceMatch?.group(1)?.replaceAll(RegExp(r'[.,]'), '');
    final parsedPrice = int.tryParse(rawPrice ?? '') ?? 58000;

    return AiQuoteProposal(
      orderCode: 'SO0128',
      product: history
          .firstWhere(
            (m) => m.fromZalo,
            orElse: () => ZaloBridgeMessage(
              id: '',
              senderName: customerName,
              text: message,
              time: '',
              fromZalo: true,
            ),
          )
          .text
          .trim(),
      pondNote: 'Trích xuất từ hội thoại khách hàng',
      quantity: qty,
      listedPrice: parsedPrice,
      floorPrice: (parsedPrice * 0.92).round(),
      dealPrice: parsedPrice,
      leadTime: '3 - 5 ngày làm việc',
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
    return 'Dạ tin vui ạ! Giám đốc đã duyệt báo giá cho đơn hàng $orderCode của $customerName:\n'
        '• Sản phẩm: $product\n'
        '• Số lượng: ${_formatVnd(quantity)}\n'
        '• Đơn giá chính thức: ${_formatVnd(unitPrice)} đ\n'
        '• Tổng giá trị đơn: ${_formatVnd(total)} đ\n'
        '• Đặt cọc 30%: ${_formatVnd(deposit)} đ\n'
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
    return 'Dạ $customerName ơi, Giám đốc vừa xem đơn $orderCode và chưa thể duyệt mức giá đề xuất ạ. Mức giá tốt nhất bên em có thể áp dụng là ${_formatVnd(suggestedPrice)} đ/sản phẩm, anh cân nhắc chốt giúp em nhé!';
  }

  /// Gọi API xác nhận cọc & chốt đơn sang `sale`, sinh tin nhắn hoàn tất gửi khách.
  /// Endpoint dự kiến: POST /ai/zalo/confirm-deposit
  Future<String> buildConfirmedOrderMessage({
    required String customerName,
    required String orderCode,
    required String product,
    required int quantity,
    required String amount,
    required String txCode,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    return 'Dạ em đã xác nhận đặt cọc thành công cho đơn $orderCode rồi ạ!\n'
        '• Sản phẩm: $product (SL: ${_formatVnd(quantity)})\n'
        '• Số tiền đã nhận: $amount (Mã GD: $txCode)\n'
        '• Trạng thái đơn hàng: ĐÃ CHỐT ĐƠN (sale)\n'
        'Bên em đang tiến hành xử lý và lên lịch giao hàng sớm nhất. Cảm ơn $customerName đã tin tưởng ủng hộ ạ!';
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
