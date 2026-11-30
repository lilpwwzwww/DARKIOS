#pragma once

#define _USE_MATH_DEFINES
#include <cmath>
#include <cstdio>

struct Vector3 {
    union {
        struct {
            float X;
            float Y;
            float Z;
        };
        float data[3];
    };

    inline Vector3();
    inline explicit Vector3(const float data[3]);
    inline explicit Vector3(float value);
    inline Vector3(float x, float y);
    inline Vector3(float x, float y, float z);

    static inline Vector3 Zero();
    static inline Vector3 One();
    static inline Vector3 Right();
    static inline Vector3 Left();
    static inline Vector3 Up();
    static inline Vector3 Down();
    static inline Vector3 Forward();
    static inline Vector3 Backward();

    static inline float Angle(Vector3 a, Vector3 b);
    static inline Vector3 ClampMagnitude(Vector3 vector, float maxLength);
    static inline float Component(Vector3 a, Vector3 b);
    static inline Vector3 Cross(Vector3 lhs, Vector3 rhs);
    static inline float Distance(Vector3 a, Vector3 b);
    static inline char ToChar(Vector3 a);
    static inline float Dot(Vector3 lhs, Vector3 rhs);
    static inline Vector3 FromSpherical(float rad, float theta, float phi);
    static inline Vector3 Lerp(Vector3 a, Vector3 b, float t);
    static inline Vector3 LerpUnclamped(Vector3 a, Vector3 b, float t);
    static inline float Magnitude(Vector3 v);
    static inline Vector3 Max(Vector3 a, Vector3 b);
    static inline Vector3 Min(Vector3 a, Vector3 b);
    static inline Vector3 MoveTowards(Vector3 current, Vector3 target, float maxDistanceDelta);
    static inline Vector3 Normalized(Vector3 v);
    static inline Vector3 Orthogonal(Vector3 v);
    static inline void OrthoNormalize(Vector3 &normal, Vector3 &tangent, Vector3 &binormal);
    static inline Vector3 Project(Vector3 a, Vector3 b);
    static inline Vector3 ProjectOnPlane(Vector3 vector, Vector3 planeNormal);
    static inline Vector3 Reflect(Vector3 vector, Vector3 planeNormal);
    static inline Vector3 Reject(Vector3 a, Vector3 b);
    static inline Vector3 RotateTowards(Vector3 current, Vector3 target, float maxRadiansDelta, float maxMagnitudeDelta);
    static inline Vector3 Scale(Vector3 a, Vector3 b);
    static inline Vector3 Slerp(Vector3 a, Vector3 b, float t);
    static inline Vector3 SlerpUnclamped(Vector3 a, Vector3 b, float t);
    static inline float SqrMagnitude(Vector3 v);
    static inline void ToSpherical(Vector3 vector, float &rad, float &theta, float &phi);

    inline Vector3& operator+=(float rhs);
    inline Vector3& operator-=(float rhs);
    inline Vector3& operator*=(float rhs);
    inline Vector3& operator/=(float rhs);
    inline Vector3& operator+=(Vector3 rhs);
    inline Vector3& operator-=(Vector3 rhs);
};

inline Vector3 operator-(Vector3 rhs);
inline Vector3 operator+(Vector3 lhs, float rhs);
inline Vector3 operator-(Vector3 lhs, float rhs);
inline Vector3 operator*(Vector3 lhs, float rhs);
inline Vector3 operator/(Vector3 lhs, float rhs);
inline Vector3 operator+(float lhs, Vector3 rhs);
inline Vector3 operator-(float lhs, Vector3 rhs);
inline Vector3 operator*(float lhs, Vector3 rhs);
inline Vector3 operator/(float lhs, Vector3 rhs);
inline Vector3 operator+(Vector3 lhs, Vector3 rhs);
inline Vector3 operator-(Vector3 lhs, Vector3 rhs);
inline bool operator==(Vector3 lhs, Vector3 rhs);
inline bool operator!=(Vector3 lhs, Vector3 rhs);

inline Vector3::Vector3() : X(0.0f), Y(0.0f), Z(0.0f) {}
inline Vector3::Vector3(const float data[3]) : X(data ? data[0] : 0.0f), Y(data ? data[1] : 0.0f), Z(data ? data[2] : 0.0f) {}
inline Vector3::Vector3(float value) : X(value), Y(value), Z(value) {}
inline Vector3::Vector3(float x, float y) : X(x), Y(y), Z(0.0f) {}
inline Vector3::Vector3(float x, float y, float z) : X(x), Y(y), Z(z) {}

inline Vector3 Vector3::Zero() { return Vector3(0.0f, 0.0f, 0.0f); }
inline Vector3 Vector3::One() { return Vector3(1.0f, 1.0f, 1.0f); }
inline Vector3 Vector3::Right() { return Vector3(1.0f, 0.0f, 0.0f); }
inline Vector3 Vector3::Left() { return Vector3(-1.0f, 0.0f, 0.0f); }
inline Vector3 Vector3::Up() { return Vector3(0.0f, 1.0f, 0.0f); }
inline Vector3 Vector3::Down() { return Vector3(0.0f, -1.0f, 0.0f); }
inline Vector3 Vector3::Forward() { return Vector3(0.0f, 0.0f, 1.0f); }
inline Vector3 Vector3::Backward() { return Vector3(0.0f, 0.0f, -1.0f); }

inline float Vector3::Dot(Vector3 lhs, Vector3 rhs) {
    return lhs.X * rhs.X + lhs.Y * rhs.Y + lhs.Z * rhs.Z;
}

inline float Vector3::SqrMagnitude(Vector3 v) {
    return v.X * v.X + v.Y * v.Y + v.Z * v.Z;
}

inline float Vector3::Magnitude(Vector3 v) {
    return std::sqrt(SqrMagnitude(v));
}

inline float Vector3::Angle(Vector3 a, Vector3 b) {
    float denom = Magnitude(a) * Magnitude(b);
    if (denom <= 1e-8f) return 0.0f;
    float v = Dot(a, b) / denom;
    if (v < -1.0f) v = -1.0f;
    if (v > 1.0f) v = 1.0f;
    return std::acos(v);
}

inline Vector3 Vector3::ClampMagnitude(Vector3 vector, float maxLength) {
    if (maxLength <= 0.0f) return Vector3::Zero();
    float length = Magnitude(vector);
    if (length > maxLength && length > 1e-8f) {
        vector *= (maxLength / length);
    }
    return vector;
}

inline float Vector3::Component(Vector3 a, Vector3 b) {
    float magB = Magnitude(b);
    if (magB <= 1e-8f) return 0.0f;
    return Dot(a, b) / magB;
}

inline Vector3 Vector3::Cross(Vector3 lhs, Vector3 rhs) {
    return Vector3(lhs.Y * rhs.Z - lhs.Z * rhs.Y,
                   lhs.Z * rhs.X - lhs.X * rhs.Z,
                   lhs.X * rhs.Y - lhs.Y * rhs.X);
}

inline float Vector3::Distance(Vector3 a, Vector3 b) {
    return Magnitude(a - b);
}

inline Vector3 Vector3::FromSpherical(float rad, float theta, float phi) {
    return Vector3(rad * std::sin(theta) * std::cos(phi),
                   rad * std::sin(theta) * std::sin(phi),
                   rad * std::cos(theta));
}

inline Vector3 Vector3::Lerp(Vector3 a, Vector3 b, float t) {
    if (t <= 0.0f) return a;
    if (t >= 1.0f) return b;
    return LerpUnclamped(a, b, t);
}

inline Vector3 Vector3::LerpUnclamped(Vector3 a, Vector3 b, float t) {
    return (b - a) * t + a;
}

inline Vector3 Vector3::Max(Vector3 a, Vector3 b) {
    return Vector3(a.X > b.X ? a.X : b.X,
                   a.Y > b.Y ? a.Y : b.Y,
                   a.Z > b.Z ? a.Z : b.Z);
}

inline Vector3 Vector3::Min(Vector3 a, Vector3 b) {
    return Vector3(a.X > b.X ? b.X : a.X,
                   a.Y > b.Y ? b.Y : a.Y,
                   a.Z > b.Z ? b.Z : a.Z);
}

inline Vector3 Vector3::MoveTowards(Vector3 current, Vector3 target, float maxDistanceDelta) {
    Vector3 d = target - current;
    float m = Magnitude(d);
    if (m <= maxDistanceDelta || m <= 1e-8f) return target;
    return current + (d * (maxDistanceDelta / m));
}

inline Vector3 Vector3::Normalized(Vector3 v) {
    float mag = Magnitude(v);
    if (mag <= 1e-8f) return Vector3::Zero();
    return v / mag;
}

inline Vector3 Vector3::Orthogonal(Vector3 v) {
    return std::fabs(v.Z) < std::fabs(v.X) ? Vector3(v.Y, -v.X, 0.0f) : Vector3(0.0f, -v.Z, v.Y);
}

inline void Vector3::OrthoNormalize(Vector3 &normal, Vector3 &tangent, Vector3 &binormal) {
    normal = Normalized(normal);
    tangent = ProjectOnPlane(tangent, normal);
    tangent = Normalized(tangent);
    binormal = ProjectOnPlane(binormal, tangent);
    binormal = ProjectOnPlane(binormal, normal);
    binormal = Normalized(binormal);
}

inline Vector3 Vector3::Project(Vector3 a, Vector3 b) {
    float sqrMagB = SqrMagnitude(b);
    if (sqrMagB <= 1e-8f) return Vector3::Zero();
    return b * (Dot(a, b) / sqrMagB);
}

inline Vector3 Vector3::ProjectOnPlane(Vector3 vector, Vector3 planeNormal) {
    return Reject(vector, planeNormal);
}

inline Vector3 Vector3::Reflect(Vector3 vector, Vector3 planeNormal) {
    return vector - 2.0f * Project(vector, planeNormal);
}

inline Vector3 Vector3::Reject(Vector3 a, Vector3 b) {
    return a - Project(a, b);
}

inline Vector3 Vector3::RotateTowards(Vector3 current, Vector3 target, float maxRadiansDelta, float maxMagnitudeDelta) {
    float magCur = Magnitude(current);
    float magTar = Magnitude(target);
    float newMag = magCur + maxMagnitudeDelta * ((magTar > magCur) - (magCur > magTar));
    float minMag = magCur < magTar ? magCur : magTar;
    float maxMag = magCur > magTar ? magCur : magTar;
    if (newMag < minMag) newMag = minMag;
    if (newMag > maxMag) newMag = maxMag;

    float totalAngle = Angle(current, target) - maxRadiansDelta;
    if (totalAngle <= 0.0f) return Normalized(target) * newMag;
    if (totalAngle >= (float)M_PI) return Normalized(-target) * newMag;

    Vector3 axis = Cross(current, target);
    float magAxis = Magnitude(axis);
    if (magAxis <= 1e-8f) {
        axis = Normalized(Cross(current, current + Vector3(3.95f, 5.32f, -4.24f)));
    } else {
        axis /= magAxis;
    }
    Vector3 dir = Normalized(current);
    Vector3 newVector = dir * std::cos(maxRadiansDelta) + Cross(axis, dir) * std::sin(maxRadiansDelta);
    return newVector * newMag;
}

inline Vector3 Vector3::Scale(Vector3 a, Vector3 b) {
    return Vector3(a.X * b.X, a.Y * b.Y, a.Z * b.Z);
}

inline Vector3 Vector3::Slerp(Vector3 a, Vector3 b, float t) {
    if (t <= 0.0f) return a;
    if (t >= 1.0f) return b;
    return SlerpUnclamped(a, b, t);
}

inline Vector3 Vector3::SlerpUnclamped(Vector3 a, Vector3 b, float t) {
    float magA = Magnitude(a);
    float magB = Magnitude(b);
    if (magA <= 1e-8f || magB <= 1e-8f) {
        return LerpUnclamped(a, b, t);
    }
    Vector3 dirA = a / magA;
    Vector3 dirB = b / magB;
    float dot = Dot(dirA, dirB);
    if (dot < -1.0f) dot = -1.0f;
    if (dot > 1.0f) dot = 1.0f;
    float theta = std::acos(dot) * t;
    Vector3 relativeVec = Normalized(dirB - dirA * dot);
    Vector3 newVec = dirA * std::cos(theta) + relativeVec * std::sin(theta);
    return newVec * (magA + (magB - magA) * t);
}

inline void Vector3::ToSpherical(Vector3 vector, float &rad, float &theta, float &phi) {
    rad = Magnitude(vector);
    if (rad <= 1e-8f) {
        rad = 0.0f;
        theta = 0.0f;
        phi = 0.0f;
        return;
    }
    float v = vector.Z / rad;
    if (v < -1.0f) v = -1.0f;
    if (v > 1.0f) v = 1.0f;
    theta = std::acos(v);
    phi = std::atan2(vector.Y, vector.X);
}

inline Vector3& Vector3::operator+=(float rhs) { X += rhs; Y += rhs; Z += rhs; return *this; }
inline Vector3& Vector3::operator-=(float rhs) { X -= rhs; Y -= rhs; Z -= rhs; return *this; }
inline Vector3& Vector3::operator*=(float rhs) { X *= rhs; Y *= rhs; Z *= rhs; return *this; }
inline Vector3& Vector3::operator/=(float rhs) {
    if (std::fabs(rhs) > 1e-8f) { X /= rhs; Y /= rhs; Z /= rhs; }
    return *this;
}
inline Vector3& Vector3::operator+=(Vector3 rhs) { X += rhs.X; Y += rhs.Y; Z += rhs.Z; return *this; }
inline Vector3& Vector3::operator-=(Vector3 rhs) { X -= rhs.X; Y -= rhs.Y; Z -= rhs.Z; return *this; }

inline char Vector3::ToChar(Vector3 a) {
    char buffer[64];
    std::snprintf(buffer, sizeof(buffer), "%.2f, %.2f, %.2f", a.X, a.Y, a.Z);
    return buffer[0];
}

inline Vector3 operator-(Vector3 rhs) { return Vector3(-rhs.X, -rhs.Y, -rhs.Z); }
inline Vector3 operator+(Vector3 lhs, float rhs) { return lhs += rhs; }
inline Vector3 operator-(Vector3 lhs, float rhs) { return lhs -= rhs; }
inline Vector3 operator*(Vector3 lhs, float rhs) { return lhs *= rhs; }
inline Vector3 operator/(Vector3 lhs, float rhs) { return lhs /= rhs; }
inline Vector3 operator+(float lhs, Vector3 rhs) { return rhs += lhs; }
inline Vector3 operator-(float lhs, Vector3 rhs) { return Vector3(lhs - rhs.X, lhs - rhs.Y, lhs - rhs.Z); }
inline Vector3 operator*(float lhs, Vector3 rhs) { return rhs *= lhs; }
inline Vector3 operator/(float lhs, Vector3 rhs) {
    return Vector3(std::fabs(rhs.X) > 1e-8f ? lhs / rhs.X : 0.0f,
                   std::fabs(rhs.Y) > 1e-8f ? lhs / rhs.Y : 0.0f,
                   std::fabs(rhs.Z) > 1e-8f ? lhs / rhs.Z : 0.0f);
}
inline Vector3 operator+(Vector3 lhs, Vector3 rhs) { return lhs += rhs; }
inline Vector3 operator-(Vector3 lhs, Vector3 rhs) { return lhs -= rhs; }
inline bool operator==(Vector3 lhs, Vector3 rhs) { return lhs.X == rhs.X && lhs.Y == rhs.Y && lhs.Z == rhs.Z; }
inline bool operator!=(Vector3 lhs, Vector3 rhs) { return !(lhs == rhs); }
