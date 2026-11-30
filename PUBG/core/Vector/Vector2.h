#pragma once

#define _USE_MATH_DEFINES
#include <cmath>
#include <cstdio>

struct Vector2 {
    union {
        struct {
            float X;
            float Y;
        };
        float data[2];
    };

    inline Vector2();
    inline explicit Vector2(const float data[2]);
    inline explicit Vector2(float value);
    inline Vector2(float x, float y);

    static inline Vector2 Zero();
    static inline Vector2 One();
    static inline Vector2 Right();
    static inline Vector2 Left();
    static inline Vector2 Up();
    static inline Vector2 Down();

    static inline float Angle(Vector2 a, Vector2 b);
    static inline Vector2 ClampMagnitude(Vector2 vector, float maxLength);
    static inline float Component(Vector2 a, Vector2 b);
    static inline float Distance(Vector2 a, Vector2 b);
    static inline float Dot(Vector2 lhs, Vector2 rhs);
    static inline Vector2 FromPolar(float rad, float theta);
    static inline Vector2 Lerp(Vector2 a, Vector2 b, float t);
    static inline Vector2 LerpUnclamped(Vector2 a, Vector2 b, float t);
    static inline float Magnitude(Vector2 v);
    static inline Vector2 Max(Vector2 a, Vector2 b);
    static inline Vector2 Min(Vector2 a, Vector2 b);
    static inline Vector2 MoveTowards(Vector2 current, Vector2 target, float maxDistanceDelta);
    static inline Vector2 Normalized(Vector2 v);
    static inline void OrthoNormalize(Vector2 &normal, Vector2 &tangent);
    static inline Vector2 Project(Vector2 a, Vector2 b);
    static inline Vector2 Reflect(Vector2 vector, Vector2 line);
    static inline Vector2 Reject(Vector2 a, Vector2 b);
    static inline Vector2 RotateTowards(Vector2 current, Vector2 target, float maxRadiansDelta, float maxMagnitudeDelta);
    static inline Vector2 Scale(Vector2 a, Vector2 b);
    static inline Vector2 Slerp(Vector2 a, Vector2 b, float t);
    static inline Vector2 SlerpUnclamped(Vector2 a, Vector2 b, float t);
    static inline float SqrMagnitude(Vector2 v);
    static inline void ToPolar(Vector2 vector, float &rad, float &theta);

    inline Vector2& operator+=(float rhs);
    inline Vector2& operator-=(float rhs);
    inline Vector2& operator*=(float rhs);
    inline Vector2& operator/=(float rhs);
    inline Vector2& operator+=(Vector2 rhs);
    inline Vector2& operator-=(Vector2 rhs);
};

inline Vector2 operator-(Vector2 rhs);
inline Vector2 operator+(Vector2 lhs, float rhs);
inline Vector2 operator-(Vector2 lhs, float rhs);
inline Vector2 operator*(Vector2 lhs, float rhs);
inline Vector2 operator/(Vector2 lhs, float rhs);
inline Vector2 operator+(float lhs, Vector2 rhs);
inline Vector2 operator-(float lhs, Vector2 rhs);
inline Vector2 operator*(float lhs, Vector2 rhs);
inline Vector2 operator/(float lhs, Vector2 rhs);
inline Vector2 operator+(Vector2 lhs, Vector2 rhs);
inline Vector2 operator-(Vector2 lhs, Vector2 rhs);
inline bool operator==(Vector2 lhs, Vector2 rhs);
inline bool operator!=(Vector2 lhs, Vector2 rhs);

inline Vector2::Vector2() : X(0.0f), Y(0.0f) {}
inline Vector2::Vector2(const float data[2]) : X(data ? data[0] : 0.0f), Y(data ? data[1] : 0.0f) {}
inline Vector2::Vector2(float value) : X(value), Y(value) {}
inline Vector2::Vector2(float x, float y) : X(x), Y(y) {}

inline Vector2 Vector2::Zero() { return Vector2(0.0f, 0.0f); }
inline Vector2 Vector2::One() { return Vector2(1.0f, 1.0f); }
inline Vector2 Vector2::Right() { return Vector2(1.0f, 0.0f); }
inline Vector2 Vector2::Left() { return Vector2(-1.0f, 0.0f); }
inline Vector2 Vector2::Up() { return Vector2(0.0f, 1.0f); }
inline Vector2 Vector2::Down() { return Vector2(0.0f, -1.0f); }

inline float Vector2::Dot(Vector2 lhs, Vector2 rhs) {
    return lhs.X * rhs.X + lhs.Y * rhs.Y;
}

inline float Vector2::SqrMagnitude(Vector2 v) {
    return v.X * v.X + v.Y * v.Y;
}

inline float Vector2::Magnitude(Vector2 v) {
    return std::sqrt(SqrMagnitude(v));
}

inline float Vector2::Angle(Vector2 a, Vector2 b) {
    float denom = Magnitude(a) * Magnitude(b);
    if (denom <= 1e-8f) return 0.0f;
    float v = Dot(a, b) / denom;
    if (v < -1.0f) v = -1.0f;
    if (v > 1.0f) v = 1.0f;
    return std::acos(v);
}

inline Vector2 Vector2::ClampMagnitude(Vector2 vector, float maxLength) {
    if (maxLength <= 0.0f) return Vector2::Zero();
    float length = Magnitude(vector);
    if (length > maxLength && length > 1e-8f) {
        vector *= (maxLength / length);
    }
    return vector;
}

inline float Vector2::Component(Vector2 a, Vector2 b) {
    float magB = Magnitude(b);
    if (magB <= 1e-8f) return 0.0f;
    return Dot(a, b) / magB;
}

inline float Vector2::Distance(Vector2 a, Vector2 b) {
    return Magnitude(a - b);
}

inline Vector2 Vector2::FromPolar(float rad, float theta) {
    return Vector2(rad * std::cos(theta), rad * std::sin(theta));
}

inline Vector2 Vector2::Lerp(Vector2 a, Vector2 b, float t) {
    if (t <= 0.0f) return a;
    if (t >= 1.0f) return b;
    return LerpUnclamped(a, b, t);
}

inline Vector2 Vector2::LerpUnclamped(Vector2 a, Vector2 b, float t) {
    return (b - a) * t + a;
}

inline Vector2 Vector2::Max(Vector2 a, Vector2 b) {
    return Vector2(a.X > b.X ? a.X : b.X, a.Y > b.Y ? a.Y : b.Y);
}

inline Vector2 Vector2::Min(Vector2 a, Vector2 b) {
    return Vector2(a.X > b.X ? b.X : a.X, a.Y > b.Y ? b.Y : a.Y);
}

inline Vector2 Vector2::MoveTowards(Vector2 current, Vector2 target, float maxDistanceDelta) {
    Vector2 d = target - current;
    float m = Magnitude(d);
    if (m <= maxDistanceDelta || m <= 1e-8f) return target;
    return current + (d * (maxDistanceDelta / m));
}

inline Vector2 Vector2::Normalized(Vector2 v) {
    float mag = Magnitude(v);
    if (mag <= 1e-8f) return Vector2::Zero();
    return v / mag;
}

inline void Vector2::OrthoNormalize(Vector2 &normal, Vector2 &tangent) {
    normal = Normalized(normal);
    tangent = Reject(tangent, normal);
    tangent = Normalized(tangent);
}

inline Vector2 Vector2::Project(Vector2 a, Vector2 b) {
    float sqrMagB = SqrMagnitude(b);
    if (sqrMagB <= 1e-8f) return Vector2::Zero();
    return b * (Dot(a, b) / sqrMagB);
}

inline Vector2 Vector2::Reflect(Vector2 vector, Vector2 planeNormal) {
    return vector - 2.0f * Project(vector, planeNormal);
}

inline Vector2 Vector2::Reject(Vector2 a, Vector2 b) {
    return a - Project(a, b);
}

inline Vector2 Vector2::RotateTowards(Vector2 current, Vector2 target, float maxRadiansDelta, float maxMagnitudeDelta) {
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

    float axis = current.X * target.Y - current.Y * target.X;
    float sign = (std::fabs(axis) <= 1e-8f) ? 1.0f : (axis / std::fabs(axis));
    Vector2 dir = Normalized(current);
    Vector2 newVector = dir * std::cos(maxRadiansDelta) + Vector2(-dir.Y, dir.X) * std::sin(maxRadiansDelta) * sign;
    return newVector * newMag;
}

inline Vector2 Vector2::Scale(Vector2 a, Vector2 b) {
    return Vector2(a.X * b.X, a.Y * b.Y);
}

inline Vector2 Vector2::Slerp(Vector2 a, Vector2 b, float t) {
    if (t <= 0.0f) return a;
    if (t >= 1.0f) return b;
    return SlerpUnclamped(a, b, t);
}

inline Vector2 Vector2::SlerpUnclamped(Vector2 a, Vector2 b, float t) {
    float magA = Magnitude(a);
    float magB = Magnitude(b);
    if (magA <= 1e-8f || magB <= 1e-8f) {
        return LerpUnclamped(a, b, t);
    }
    Vector2 dirA = a / magA;
    Vector2 dirB = b / magB;
    float dot = Dot(dirA, dirB);
    if (dot < -1.0f) dot = -1.0f;
    if (dot > 1.0f) dot = 1.0f;
    float theta = std::acos(dot) * t;
    Vector2 relativeVec = Normalized(dirB - dirA * dot);
    Vector2 newVec = dirA * std::cos(theta) + relativeVec * std::sin(theta);
    return newVec * (magA + (magB - magA) * t);
}

inline void Vector2::ToPolar(Vector2 vector, float &rad, float &theta) {
    rad = Magnitude(vector);
    theta = std::atan2(vector.Y, vector.X);
}

inline Vector2& Vector2::operator+=(float rhs) { X += rhs; Y += rhs; return *this; }
inline Vector2& Vector2::operator-=(float rhs) { X -= rhs; Y -= rhs; return *this; }
inline Vector2& Vector2::operator*=(float rhs) { X *= rhs; Y *= rhs; return *this; }
inline Vector2& Vector2::operator/=(float rhs) {
    if (std::fabs(rhs) > 1e-8f) { X /= rhs; Y /= rhs; }
    return *this;
}
inline Vector2& Vector2::operator+=(Vector2 rhs) { X += rhs.X; Y += rhs.Y; return *this; }
inline Vector2& Vector2::operator-=(Vector2 rhs) { X -= rhs.X; Y -= rhs.Y; return *this; }

inline Vector2 operator-(Vector2 rhs) { return Vector2(-rhs.X, -rhs.Y); }
inline Vector2 operator+(Vector2 lhs, float rhs) { return lhs += rhs; }
inline Vector2 operator-(Vector2 lhs, float rhs) { return lhs -= rhs; }
inline Vector2 operator*(Vector2 lhs, float rhs) { return lhs *= rhs; }
inline Vector2 operator/(Vector2 lhs, float rhs) { return lhs /= rhs; }
inline Vector2 operator+(float lhs, Vector2 rhs) { return rhs += lhs; }
inline Vector2 operator-(float lhs, Vector2 rhs) { return Vector2(lhs - rhs.X, lhs - rhs.Y); }
inline Vector2 operator*(float lhs, Vector2 rhs) { return rhs *= lhs; }
inline Vector2 operator/(float lhs, Vector2 rhs) {
    return Vector2(std::fabs(rhs.X) > 1e-8f ? lhs / rhs.X : 0.0f,
                   std::fabs(rhs.Y) > 1e-8f ? lhs / rhs.Y : 0.0f);
}
inline Vector2 operator+(Vector2 lhs, Vector2 rhs) { return lhs += rhs; }
inline Vector2 operator-(Vector2 lhs, Vector2 rhs) { return lhs -= rhs; }
inline bool operator==(Vector2 lhs, Vector2 rhs) { return lhs.X == rhs.X && lhs.Y == rhs.Y; }
inline bool operator!=(Vector2 lhs, Vector2 rhs) { return !(lhs == rhs); }
