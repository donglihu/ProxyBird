import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/asymmetric/api.dart';
import 'package:proxypin/network/util/cert/basic_constraints.dart';
import 'package:proxypin/network/util/cert/cert_data.dart';
import 'package:proxypin/network/util/cert/extension.dart';
import 'package:proxypin/network/util/cert/key_usage.dart' as x509;
import 'package:proxypin/network/util/cert/x509.dart';
import 'package:proxypin/network/util/crypto.dart';

X509CertificateData placeholderCA(Map<String, String> subject) {
  return X509CertificateData(
    version: 3,
    serialNumber: BigInt.one,
    signatureAlgorithm: '1.2.840.113549.1.1.11',
    issuer: subject,
    validity: X509CertificateValidity(
      notBefore: DateTime.now(),
      notAfter: DateTime.now().add(const Duration(days: 365)),
    ),
    subject: subject,
    publicKeyData: X509CertificatePublicKeyData(algorithm: 'RSA'),
    subjectAlternativNames: <String>[],
    signature: '',
  );
}

const subject = {
  'C': 'CN',
  'ST': 'BJ',
  'L': 'Beijing',
  'O': 'Proxy',
  'OU': 'ProxyBird',
};

void main() {
  group('X509 root CA', () {
    test('self-signed root CA can be parsed and CN matches issuer', () {
      final pair = CryptoUtils.generateRSAKeyPair();
      final pub = pair.publicKey as RSAPublicKey;
      final pri = pair.privateKey as RSAPrivateKey;
      final map = Map<String, String>.from(subject)..['CN'] = 'ProxyBird CA (test)';

      final pem = X509Utils.generateSelfSignedCertificate(
        placeholderCA(map),
        pub,
        pri,
        365,
        sans: [map['CN']!],
        serialNumber: '17439',
        issuer: map,
        subject: map,
        keyUsage: x509.ExtensionKeyUsage(x509.ExtensionKeyUsage.keyCertSign),
        extKeyUsage: [ExtendedKeyUsage.SERVER_AUTH],
        basicConstraints: BasicConstraints(isCA: true),
      );

      expect(pem, contains('BEGIN CERTIFICATE'));
      final parsed = X509Utils.x509CertificateFromPem(pem);
      // 解析后的 DN 以 OID 为键：2.5.4.3 = CN
      expect(parsed.subject['2.5.4.3'], 'ProxyBird CA (test)');
      expect(parsed.issuer['2.5.4.3'], 'ProxyBird CA (test)');
      expect(parsed.signatureAlgorithm, anyOf('sha256WithRSAEncryption', '1.2.840.113549.1.1.11'));
    });

    test('private key PEM roundtrip keeps modulus', () {
      final pair = CryptoUtils.generateRSAKeyPair();
      final pri = pair.privateKey as RSAPrivateKey;
      final pem = CryptoUtils.encodeRSAPrivateKeyToPem(pri);
      expect(pem, contains('PRIVATE KEY'));
      final back = CryptoUtils.rsaPrivateKeyFromPem(pem);
      expect(back.modulus, pri.modulus);
    });
  });
}
