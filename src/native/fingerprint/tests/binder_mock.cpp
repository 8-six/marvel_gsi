#include <cstdint>
#include <cstring>
#include <vector>

struct AParcel {
  std::vector<int32_t> data;
  int pos = 0;
};

typedef int (*OnTransact)(void*, uint32_t, const AParcel*, AParcel*);

struct Class {
  OnTransact onTransact;
};

struct Binder {
  Class* clazz;
};

extern "C" {

Class* AIBinder_Class_define(const char*, void*, void*, OnTransact onTransact) {
  return new Class{onTransact};
}

const Class* AIBinder_getClass(Binder* binder) {
  return binder->clazz;
}

int AIBinder_transact(Binder* binder, uint32_t code, AParcel**, AParcel**, uint32_t) {
  return binder->clazz->onTransact(nullptr, code, nullptr, nullptr);
}

int mock_call(Class* clazz, uint32_t code, AParcel* out) {
  return clazz->onTransact(nullptr, code, nullptr, out);
}

int32_t AParcel_getDataPosition(const AParcel* parcel) {
  return parcel->pos * 4;
}

int AParcel_setDataPosition(const AParcel* parcel, int32_t pos) {
  if (pos < 0 || pos % 4 || (size_t)pos / 4 > parcel->data.size())
    return -22;

  const_cast<AParcel*>(parcel)->pos = pos / 4;
  return 0;
}

int AParcel_readInt32(const AParcel* parcel, int32_t* value) {
  if ((size_t)parcel->pos >= parcel->data.size())
    return -61;

  *value = parcel->data[const_cast<AParcel*>(parcel)->pos++];
  return 0;
}

int AParcel_writeInt32(AParcel* parcel, int32_t value) {
  if ((size_t)parcel->pos < parcel->data.size()) {
    parcel->data[parcel->pos] = value;
  } else {
    parcel->data.push_back(value);
  }

  parcel->pos++;
  return 0;
}

}  // extern "C"
